# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users

CPAN authors and maintainers are the main users. Before they change or remove an API, a
variable or a coding pattern, they search the source of every CPAN distribution to see who
depends on it. The project started this way, during the work to remove `.` from `@INC`. Security researchers come second: they look for a risky
pattern (a function call, an unsafe idiom) across all of CPAN.

## Product Purpose

grep::metacpan runs `git grep` over an extract of the latest release of every CPAN
distribution and shows the matches grouped by distribution. Success: a user gets a complete,
trustworthy list of matches fast, narrows it (file pattern, distribution, case, files only),
and opens the matching lines in context or on metacpan.org.

## Positioning

It searches the actual source of all of CPAN with a regular expression, not an index of names
or documentation. The results come from `git grep`, so a match is the real text of the file.

## Operating Context

- Users arrive from a terminal session or from metacpan.org, often with a regular expression
  ready. They scan many result lines, refine the query, and page through results.
- An HTTP API (`/api`) returns the same results as JSON for scripts.
- A query that is new to the server can be slow (the grep runs on demand); repeated queries
  come from a cache. The page shows a loading overlay while a search runs.
- The extract is refreshed on a schedule; the home page shows the date of the index.

## Capabilities and Constraints

- Query: fixed string or PCRE regular expression, case-insensitive option.
- Filters: file name patterns (`qft`), one distribution (`qd`), files to ignore (`qifl`), list
  files only (`qls`).
- Results: one block per distribution, its matching files, the matched lines with line
  numbers; pagination; recent searches kept in a cookie.
- Server-rendered pages (Perl, Dancer2, Template Toolkit); vanilla JavaScript; no build step.
- Enforced Content-Security-Policy: no inline script or style; scripts only from the site and
  one CDN (Prism, for syntax colours).
- Open source; contributions come from the Perl community.

## Brand Commitments

- Name: grep::metacpan (grep.metacpan.org), part of the MetaCPAN family.
- The logo comes from the MetaCPAN logo, adapted for grep::metacpan; it must stay recognisable.
- The site should feel related to metacpan.org.

## Evidence on Hand

- Real content only: search results, the about, FAQ, API and source-code pages
  (`src/views/`).
- No testimonials, usage numbers or benchmarks exist; do not invent them.

## Product Principles

1. Completeness and accuracy of the results come before looks.
2. The results and the code are the interface; everything else stays out of the way.
3. Fast to scan in a long session: dense, calm, predictable.
4. Every page works without JavaScript tricks the CSP would block.

## Accessibility & Inclusion

WCAG 2.2 AA: text contrast at least 4.5:1 in both themes, full keyboard use, a visible focus
ring, and the reduced-motion setting honoured.
