# AGENTS.md

Instructions for anyone, human or AI agent, who changes metacpan-grep-front-end. `CLAUDE.md` only
imports this file: add or change an instruction here, never in `CLAUDE.md`. How the project uses AI
is in [AI_POLICY.md](AI_POLICY.md); how to report a vulnerability is in [SECURITY.md](SECURITY.md).

## What is this project

A Perl/Dancer2 web application powering [grep.metacpan.org](https://grep.metacpan.org), a regex
search engine for all of CPAN. It runs `git grep` against a local checkout of
[metacpan-cpan-extracted](https://github.com/metacpan/metacpan-cpan-extracted) and presents results
with syntax highlighting.

## The repositories that work together

| Repository | Role |
|---|---|
| [metacpan-grep-front-end](https://github.com/metacpan/metacpan-grep-front-end) | this web application |
| [metacpan-grep-builder](https://github.com/metacpan/metacpan-grep-builder) | refreshes the extracted CPAN from a CPAN mirror |
| [metacpan-cpan-extracted](https://github.com/metacpan/metacpan-cpan-extracted) | every latest distribution unpacked in one git repository (~20 GB); production searches it |
| [metacpan-cpan-extracted-lite](https://github.com/metacpan/metacpan-cpan-extracted-lite) | a small extract for development and for CI |

Never clone `metacpan-cpan-extracted` for development: use the lite repository, cloned next to this
one (`../metacpan-cpan-extracted-lite`).

## Quick start

```bash
make             # clones ../metacpan-cpan-extracted-lite if missing, then the dev server on :5010
make test        # full test suite in Docker (clones the extract too)
make bash        # shell in the running container, then: prove -l -Ilib -r -v t
```

The app runs on port 3000 inside Docker, mapped to `${HOST_PORT:-8088}` on the host. A template-only
test such as `src/t/last-search-xss.t` also runs outside Docker with `prove src/t/<file>.t` when
`Template` and `Test2::Suite` are installed.

## Architecture

```
src/
├── app.psgi              # Plack entry point (Deflater middleware)
├── lib/
│   ├── grepcpan.pm       # Dancer2 app: routes, history cookie, templates
│   └── GrepCpan/
│       ├── Grep.pm       # core search engine (git grep, caching, forking)
│       ├── Zoekt.pm      # lists the matching files from a zoekt index (off by default)
│       └── std.pm        # pragma module (strict, warnings, signatures)
├── views/                # Template Toolkit templates, <% %> tags
│   ├── layouts/main.tt   # HTML shell (design-system CSS, theme.js, Prism core + perl from the CDN)
│   ├── _display.tt       # search form + results wrapper
│   ├── main/_search_form.tt  # the one search form (home and results pages)
│   ├── main/_header.tt, _footer.tt, _logo.tt  # top bar, footer, inline SVG logo
│   ├── main/_last_search.tt  # "Your recent searches" panel
│   ├── show-search.tt    # code results, one <code> element per line
│   └── show-ls.tt        # file-list results
├── public/
│   ├── design-system/    # copy of design-system/ (make design-system), never edit by hand
│   ├── javascripts/grepcpan.js  # client logic (vanilla JS)
│   └── 404.html, 500.html  # static error pages
├── bin/zoekt-index       # builds or refreshes the zoekt index at HEAD
├── t/                    # test suite (Test2::Suite + prove)
└── config.yml            # Dancer2 + app config
design-system/            # tokens, components, theme toggle, gallery
DESIGN.md                 # design system source of truth (tokens + rules)
PRODUCT.md                # who uses the site and why (read by the impeccable skill)
tools/                    # pre-commit.pl, check-design-system.pl, check-raw-colours.pl, check-tidy.sh
```

### Core search flow

1. **Route** (`grepcpan.pm`) receives the query params `q`, `qd`, `qft`, `qci`, `qls`, `qifl`.
2. **Sanitization** (`_sanitize_search`) strips newlines and NULs and keeps every other character.
3. **Flavor detection** (`_get_git_grep_flavor`) picks `--fixed-string` or `-P` (PCRE).
4. **Regex validation** (`_validate_pcre_pattern`) rejects invalid PCRE before grep runs.
5. **Cache check** (`_get_match_cache`) looks for Sereal-encoded cache files.
6. **Fork + grep** (`run_git_cmd_limit`) forks a child that runs `git grep -l`, streams results back
   through a pipe, and writes a raw cache file in the background. When a zoekt index is set, it
   lists the files first (see [Zoekt file index](#zoekt-file-index)).
7. **Pagination** (`get_list_of_files_to_search`) selects the files of the current page.
8. **Context grep** (`_do_search`) runs `git grep -C` on those files and parses the blocks.
9. **Rendering**: the templates show the results with Prism.js highlighting.

### Forking model

- **Parent**: reads up to `limit` lines from the pipe, then sends `USR1` to the child.
- **Child**: runs `git grep`, writes to the pipe and the cache file, and detaches with `setsid()`
  after `USR1` to keep caching in the background.
- **Worker slots**: `check_if_a_worker_is_available` takes `flock()` on numbered files to cap
  concurrent grep processes.

### Caching

- Cache files live in `var/tmp/` (configurable), as Sereal (`.cache`) and raw text (`.cache.raw`).
- The cache key is the MD5 of the git command arguments.
- `END_OF_FILE_MARKER` marks a finished background search; `TOO_BUSY_MARKER` means every worker
  slot is taken.
- Bump `grepcpan.cache.version` in `config.yml` to invalidate every cache.

### Zoekt file index

Step 6 reads every file of CPAN, which takes 10 s or more on a cold disk.
[Zoekt](https://github.com/sourcegraph/zoekt) is a trigram index: `GrepCpan::Zoekt` asks
`zoekt-webserver` for the same file list in less than 1 s. Step 8 still runs `git grep`.

- **On and off**: set `GREPCPAN_ZOEKT_URL` (for example `http://127.0.0.1:6070`) to turn it on;
  unset it to turn it off. No code change and no new image.
- **Scope**: a `--fixed-string` search of 3 characters or more. These run `git grep`: a PCRE search,
  a shorter one, a case-insensitive one with a non-ASCII letter, `k` or `s` (zoekt also matches `K`
  U+212A and `ſ` U+017F; git folds ASCII only), and one that is part of the text zoekt stores for a
  file it skips (`NOT-INDEXED: contains binary content`).
- **Fallback**: `git grep` runs when the index is not at the `HEAD` of the work tree, the server does
  not answer, a limit or the 3 s timer cut the list short (`FilesSkipped`, `ShardsSkipped`), or a
  path holds a character git prints quoted (non-ASCII, a control character, `"` or `\`). A server
  failure or a stale index also makes `git grep` answer alone for 60 s, with one warning. The two
  engines share the cache files. A symlink is left out of the zoekt list, as `git grep` skips it.
- **Known differences**: zoekt does not index binary files or files over 100 MB, so a search no
  longer lists a `.png` or a `.tar`. When more files match than `files_git_run_bg`, zoekt answers at
  once with that many files (the list is flagged incomplete), and they can be other files than the
  first ones git finds.
- **Clean checkout**: zoekt indexes the `HEAD` commit and `git grep` reads the work tree, so the
  repository must be a full clone (zoekt skips a tree it cannot read) with no local change.
- **Index**: `bin/zoekt-index [repository] [index directory]` (default `/var/zoekt`) indexes `HEAD`
  and swaps the index atomically. Run it after each refresh of the repository. The index takes
  about the size of the repository on disk.
- **Serve**: `zoekt-webserver -index /var/zoekt -listen 127.0.0.1:6070 -html=false -rpc`.
- **Try it**: `make up-zoekt` (`docker-compose.zoekt.yml`) indexes the lite extract and serves it.
- **Tests**: `t/GrepCpan-Zoekt-parity.t` compares `do_search` with and without the index; it skips
  when the zoekt binaries are missing. `t/GrepCpan-Zoekt-list-files.t` covers each fallback with a
  fake server. The `Dockerfile` builds the zoekt binaries in a `zoekt` stage.

## Configuration

`src/config.yml`:
- `grepcpan.gitrepo`: path to the extracted CPAN git repository.
- `grepcpan.maxworkers`: concurrent grep slots (flock-controlled).
- `grepcpan.timeout.user_search` (18 s) and `grepcpan.timeout.grep_search` (900 s).
- `grepcpan.limit.files_per_search` (60) and `grepcpan.limit.files_git_run_bg` (2000).
- `grepcpan.cookie.history_name` and `history_size`: the recent-searches cookie.
- The `GREPCPAN_ZOEKT_URL` environment variable turns on the zoekt file index.

Docker: `Dockerfile` (a `zoekt` stage, then two stages from `metacpan/metacpan-base`),
`docker-compose.yml` plus the `.dev`, `.test`, `.test-setup` and `.zoekt` overrides; environment
files in `config/docker-compose.*.env`.

## Deployment

A merge to `master` deploys. `.github/workflows/build-container.yml` builds and pushes the image,
then `metacpan/metacpan-actions/update-deployed-tag` points the production deployment at the new
tag; the site serves it a few minutes later. A pull request runs `.github/workflows/testsuite.yml`
only. So a merge is a release: merge only what you would ship today.

## Security rules

- Every value from the request, the cookie or a search result reaches a template through a filter:
  `| html` (or `| html_entity`) in HTML text and attributes, `| uri` inside a URL and then `| html`
  around the whole URL in an attribute. Apply `truncate` before `html`, never after, so an entity is
  never cut in half.
- Never interpolate a request value into a Perl regex without `quotemeta`.
- Run git through `Git::Repository` with a list of arguments, never through a shell string.
- A security change carries a test that fails on the old code (see `src/t/last-search-xss.t`).
- Report a vulnerability privately as [SECURITY.md](SECURITY.md) says, never in a public issue or
  pull request.

## Conventions

- **Perl**: 5.36+ (`use v5.036` in `Grep.pm`; signatures through `GrepCpan::std`). Every sub uses
  signatures. Objects use `Simple::Accessor`, no Moose or Moo.
- **Templates**: Template Toolkit with `<% %>` tags (`config.yml`).
- **JavaScript**: vanilla, no framework, no jQuery in app code.
- **Style**: `perltidy` (version 20250311) with `.perltidyrc`, `perlcritic` with `.perlcriticrc`.
  CI (`.github/workflows/lint.yml`) runs `perlcritic` on every file and `tools/check-tidy.sh` on
  the changed ones: a file tidy on `master`, or new, must stay tidy; a file already untidy only
  warns. Tidy a file you change: `perltidy --profile=.perltidyrc -b -bext=/ <file>`.
- **Design**: a change a user can see starts in the root `DESIGN.md` (the source of truth) and
  `design-system/`. Use a token from `design-system/tokens.css` for every colour, size and space. Never
  edit `src/public/design-system/`: change `design-system/`, then run `make design-system`. CI runs
  `tools/check-design-system.pl` (tokens match `DESIGN.md`, text contrast 4.5:1 in both themes,
  the copies match) and `tools/check-raw-colours.pl` (no raw colour in `src/`).
- **Design review**: the impeccable skill (`.claude/skills/impeccable/`, Apache-2.0) reads
  `PRODUCT.md` and `DESIGN.md`; run `/impeccable critique <page>` or `/impeccable audit <page>`.
  CI runs its detector on `design-system/gallery.html` (`npx impeccable detect`, pinned version,
  telemetry off); run it on a changed page of the local site too.
- **PR titles**: CI checks the title against Conventional Commits (lowercase subject).
- **Tests**: `Test2::Bundle::Extended`, run by `prove`. Build fixtures with `File::Temp`; mock a git
  repository with `git init`, `git add`, `git commit`. Every bug fix carries a test that fails before
  the fix.
- **Commits**: Conventional Commits, `type(scope): summary` with a lowercase summary
  (`feat`, `fix`, `docs`, `refactor`, `test`, `chore`, `ci`, `perf`, `build`, `style`, `revert`).
- **Language**: every file, comment, commit message and pull request in English.
- **Secrets**: `.env` is a symlink to a committed, secret-free file in `config/`. Never commit a
  token, a key or a password.

## Code quality

- Keep it simple: the smallest change that solves the problem, with no speculative options.
- Do not repeat yourself, but do not abstract before the third copy.
- One reason to change per sub: routes in `grepcpan.pm`, search logic in `GrepCpan::Grep`.
- A comment says what the code does now, in three lines at most; history belongs in git.
- No dead code: delete it, git keeps it.
- Fail loudly: never swallow an error to make a test pass.

## Known issues

- 16 of the 21 Perl files under `src/` are not tidy yet; they get tidy one by one, when a change
  touches them.
