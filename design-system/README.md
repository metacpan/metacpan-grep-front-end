# design-system/

The design system of grep.metacpan.org. Start here for any change a user can see.

| File | What it is |
|---|---|
| `DESIGN.md` | The source of truth: the tokens (front matter) and the rules for using them. |
| `tokens.css` | The same tokens as CSS custom properties, light and dark themes. |
| `components.css` | Every UI part, drawn once with tokens only. Every class starts with `gc-`. |
| `theme.js` | The theme toggle: a `[data-theme-toggle]` button switches light and dark and remembers the choice. |
| `gallery.html` | Every colour, type size and component on one page. Open it in a browser; the toggle switches the theme. |
| `screenshots/` | The gallery in both themes, desktop (1280 px) and narrow (390 px): the target look of the pages. |

Planned next:

- `make design-system`: copies the runtime files into `src/public/`, with a test that fails
  when the copy drifts.
- A CI lint that refuses a raw colour or size in `src/views/` and `src/public/css/`.

To change a token:

1. Edit `DESIGN.md` and `tokens.css` together (the dark values sit twice in `tokens.css`).
2. Check the contrast of each changed text colour on its backgrounds (4.5:1 or more).
3. Run `perl tools/check-design-system.pl` from the repository root (CI runs it too). It also
   refuses a raw colour or size in `components.css`, an undefined token, and a colour with no
   swatch in `gallery.html`.
4. Open `gallery.html` in both themes and refresh `screenshots/` when the look changes.
