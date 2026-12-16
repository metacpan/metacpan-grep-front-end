---
name: grep::metacpan
description: A quiet, dense design system for searching all of CPAN, inspired by metacpan.org.
colors:
  bg: "#f6f7f9"
  surface: "#ffffff"
  surface-2: "#eef0f3"
  border: "#dfe2e6"
  border-strong: "#c3c8cf"
  text: "#1f2328"
  muted: "#5a6370"
  link: "#1d5fbf"
  link-hover: "#16498f"
  ring: "#1d5fbf"
  bar-bg: "#222326"
  bar-text: "#ffffff"
  bar-muted: "#b9bec6"
  bar-accent: "#ff5c70"
  accent: "#c8102e"
  on-accent: "#ffffff"
  danger: "#b42318"
  danger-bg: "#fdecea"
  success: "#17692f"
  success-bg: "#e6f4ea"
  info-bg: "#e8f0fb"
  match-bg: "#ffe58a"
  match-text: "#1f2328"
  match-line-bg: "#fff8db"
  code-bg: "#f6f8fa"
  code-text: "#1f2328"
  code-gutter: "#8a929c"
  syn-comment: "#5a6370"
  syn-keyword: "#a3112e"
  syn-string: "#0b6b3a"
  syn-number: "#8a4b00"
  syn-function: "#1d5fbf"
  syn-variable: "#6b2fa3"
colors-dark:
  bg: "#111214"
  surface: "#1a1c1f"
  surface-2: "#24272b"
  border: "#2e3136"
  border-strong: "#454a51"
  text: "#e6e8eb"
  muted: "#9aa2ab"
  link: "#7cb0ff"
  link-hover: "#a8caff"
  ring: "#7cb0ff"
  bar-bg: "#0a0b0c"
  bar-muted: "#a9afb7"
  accent: "#ff5c70"
  on-accent: "#111214"
  danger: "#ff7b72"
  danger-bg: "#3a1714"
  success: "#3fb950"
  success-bg: "#13281a"
  info-bg: "#15243a"
  match-bg: "#6b5400"
  match-text: "#fff3c4"
  match-line-bg: "#2a2410"
  code-bg: "#16181b"
  code-text: "#e6e8eb"
  code-gutter: "#6e7681"
  syn-comment: "#8b949e"
  syn-keyword: "#ff7b8a"
  syn-string: "#7ee2a8"
  syn-number: "#ffb86b"
  syn-function: "#7cb0ff"
  syn-variable: "#d2a8ff"
typography:
  body:
    fontFamily: '-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif'
    fontSize: "14px"
    lineHeight: 1.5
  code:
    fontFamily: 'ui-monospace, "SFMono-Regular", Menlo, Consolas, "Liberation Mono", monospace'
    fontSize: "13px"
    lineHeight: 1.45
  title:
    fontSize: "28px"
    fontWeight: 700
    lineHeight: 1.25
spacing:
  s-1: "4px"
  s-2: "8px"
  s-3: "12px"
  s-4: "16px"
  s-6: "24px"
  s-8: "32px"
  s-12: "48px"
rounded:
  sm: "4px"
  md: "6px"
  pill: "999px"
---

# Design System: grep::metacpan

> The tokens above are mirrored 1:1 by [`design-system/tokens.css`](design-system/tokens.css),
> the runtime source of truth for both themes; `tools/check-design-system.pl` fails when the two
> disagree or a text colour falls below 4.5:1. Every colour, type size and space of the site has
> one name here. A UI change starts in this file and in [`design-system/`](design-system/).

## Overview

**Creative North Star: "The Reference Desk"**

A quiet library desk: an exact index, calm type, nothing decorative. The results and the code
are the content; the chrome is only the shelves around them. Every choice is checked against
one question: does it help a CPAN author read many matches fast and trust them?

The mood is calm, dense and exact. Visual anti-references: SaaS landing pages, dashboards with
cards everywhere, gradients, glow, glass, decorative images, and any mark that exists only to
look designed (a tab underline, a side bar on a box, a pill around a plain action).

grep::metacpan searches the source of every CPAN distribution. People come with a regular
expression, read many result lines fast, and open a file to read the match in context. The
design serves that task: dense, calm and readable for a long session.

The style is inspired by metacpan.org, so the two sites feel related: a dark top bar, a white
(or near-black) reading surface, blue links, and the CPAN red as a small accent. It is the
project's own: the grep match highlight is its signature colour.

**Key characteristics:**
- Content first: results and code take the width; chrome stays small.
- One hue per job: blue for links and focus, red for the brand accent, yellow for a match.
- Light is the default. Dark follows the OS setting; the toggle forces either theme.
- Flat and border-based; a shadow only for something that floats (a menu, a popover).
- Every text colour passes WCAG AA (4.5:1) on every surface it is used on, in both themes.

## Colors

### Surfaces and text
| Token | Use |
|---|---|
| `--bg` | the page behind the content |
| `--surface` | cards, the results list, the search panel |
| `--surface-2` | a hovered row, a table header, a quiet panel |
| `--border`, `--border-strong` | dividers; a control's outline |
| `--text` | body text |
| `--muted` | secondary text: counts, paths, hints |
| `--link`, `--link-hover` | links and the primary action |
| `--ring` | the keyboard focus outline |

### Named colours
- **Index Blue** (`--link`, #1d5fbf light / #7cb0ff dark): links, focus, the secondary actions.
- **CPAN Red** (`--accent`, #c8102e light / #ff5c70 dark): the brand mark and the one main
  button (Search). Never text, never a link, never a state mark.
- **Highlighter Yellow** (`--match-bg`, #ffe58a light / #6b5400 dark): only a grep match.

### Named rules
**The One Marker Rule.** Yellow means "grep matched here" and nothing else.
**The Quiet Shelf Rule.** Chrome (the top bar, the footer) states where you are with text
weight and brightness only; no underline bar, no pill, no badge.

### The top bar
The bar is dark in both themes, like metacpan.org: `--bar-bg`, `--bar-text` for the brand and
the current page, `--bar-muted` for the other links and the theme toggle, and `--bar-accent`
for the red half of the brand name.

### Accent and status
- `--accent` / `--on-accent`: the brand mark and a rare call to action. Never for body text.
- `--danger` on `--danger-bg`: an error or a refused query.
- `--success` on `--success-bg`: a confirmation.
- `--info-bg`: a neutral notice behind `--text`.

### Matches and code
- `--match-bg` with `--match-text`: the matched characters. Nothing else uses yellow.
- `--match-line-bg`: the whole line that holds a match.
- `--code-bg`, `--code-text`, `--code-gutter`: the file view and result snippets.
- `--syn-*`: the syntax colours for Prism tokens, tuned for each theme.

## Typography

- **Sans** (`--font-sans`): the system UI stack; no web font to load.
- **Mono** (`--font-mono`): code, file paths, the query field.
- Scale: `--fs-xs` 12, `--fs-sm` 13, `--fs-md` 14 (body), `--fs-lg` 16, `--fs-xl` 20,
  `--fs-2xl` 28 (the home title). Code is `--fs-sm`.
- Weights: `--fw-regular`, `--fw-medium` for labels, `--fw-bold` for titles and the match count.
- Headings balance their lines (`text-wrap: balance`); paragraphs and list items avoid a lone
  last word (`text-wrap: pretty`). Line numbers and counts use tabular numerals.
- Selected text uses `--info-bg` behind `--text` in both themes.

## Layout

- Space steps: `--s-1` 4 · `--s-2` 8 · `--s-3` 12 · `--s-4` 16 · `--s-6` 24 · `--s-8` 32 ·
  `--s-12` 48. Use the scale; no in-between value.
- `--bar-height` for the top bar, `--content-max` for the page width.
- `--measure` (55ch) caps the width of running text (headings, paragraphs, lists) on text
  pages; code blocks and tables keep the full page width.

## Elevation & Depth

- `--shadow-1` for a card that needs a lift, `--shadow-2` for a menu. Most things have only a
  border.

## Shapes

- Radius: `--r-sm` for inputs and code, `--r-md` for cards, `--r-pill` for badges.

## Components

Each component is drawn once in [`design-system/components.css`](design-system/components.css) and shown in
[`design-system/gallery.html`](design-system/gallery.html), in both themes:

- **Top bar** (`gc-topbar`): logo, site links, the theme toggle (`gc-theme-toggle`). The current
  page link carries `aria-current="page"` and shows in `--bar-text` at `--fw-medium`; the other
  links and the toggle are plain `--bar-muted` text that brightens on hover.
- **Search box** (`gc-search`, `gc-input`, `gc-button`, `gc-check`): the query field, the file,
  distribution and ignore filters, the options. The filters stack below 720 px.
- **Results** (`gc-summary`, `gc-result`, `gc-badge`): one section per distribution, its files,
  and the matched lines. A section is separated by a top border, not boxed: the code block is
  the only framed element in a result.
- **File view** (`gc-file__path`, `gc-code`): a `div.gc-code` holds one
  `code.gc-code__line.language-perl` per line, its number in `data-n`; a matched line adds
  `is-match`. Prism colours each line on its own (`.token` classes); `mark.gc-match` marks a
  matched word where the server knows it.
- **Pager** (`gc-pager`): previous, numbered pages, next. The current page carries
  `aria-current="page"`, a dead arrow `aria-disabled="true"`.
- **Notice** (`gc-notice`, `--danger`, `--success`): info, error and success messages; a full
  border in the state colour and a tinted background.
- **Footer** (`gc-footer`): links and credits; centred on the home page, where the content is
  centred, left-aligned elsewhere.
- **Logo** (`gc-logo`): the inline SVG of `src/views/main/_logo.tt`; the letters take the text
  colour and the dots `--accent`, so it reads in both themes.
- **Page body** (`gc-main`): the space between the top bar and the content.
- **Home** (`gc-hero`): the logo, the search box and the index date, centred.
- **Recent searches** (`gc-recent`): the last searches on one wrapping line.
- **Text page** (`gc-prose`): About, FAQ, API and source code.
- **Loading** (`gc-overlay`, `gc-spinner`): covers the page while a search runs.

`components.css` uses tokens only: no raw colour and no raw size (a media query is the one
exception). `tools/check-design-system.pl` checks it.

## Themes

- Light values sit on `:root`.
- Dark values apply with `@media (prefers-color-scheme: dark)` unless `<html data-theme="light">`,
  and always with `<html data-theme="dark">`.
- The toggle (`theme.js`) writes `data-theme` on `<html>` and remembers it in `localStorage`;
  with no saved choice the OS setting wins.
- `tokens.css` holds the dark values twice (the media query and the attribute). The test
  checks that the two copies are equal.

## Do's and Don'ts

- **Do** use a token for every colour, size and space. A raw value outside `design-system/` is a bug.
- **Do** check a new colour pair for 4.5:1 in both themes before you add it.
- **Do** keep the match highlight the only yellow on the page.
- **Don't** add a web font, a gradient or a decorative image.
- **Don't** use `--accent` for text or links.
- **Don't** add a token for a single use; reuse the nearest one.
- **Don't** put a card inside a card; a framed element inside a framed element is a bug.
- **Don't** mark a box with a bar down one side; use a full border or a tint.
- **Don't** mark the current page with an underline, a box or a colour; use `--bar-text` and
  `--fw-medium` (The Quiet Shelf Rule).
- **Do** run the impeccable detector on a changed page (see `AGENTS.md`); it must report 0
  findings.
