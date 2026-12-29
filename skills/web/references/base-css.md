# base.css — reset + typography, set once

Load `references/base-css.md` whenever you create or change the base stylesheet. The template is `templates/base.css`; this file is its contract.

## The philosophy (aribase.css, kept)

Aribase.css (2016, v4.2.0 in 2018) made one argument: **a single file containing reset *and* typography, where every element is set to its final value once — never reset now and overridden later.** Reset-only files (Meyer's) force overrides; normalize-only files leave you styling every tag anyway; frameworks ship hundreds of unused classes. One compact, element-first file, tokens on `:root`, modern browsers only, then you focus on layout. `base.css` keeps that argument and fixes everything that aged.

| Aribase v4.2.0 | base.css | Why |
|---|---|---|
| `line-height: 1.714em` on body | unitless `1.6` | em line-height inherits as a fixed length; nested smaller text gets oversized leading |
| `overflow-x: hidden`, `position: relative`, `body:before` margin hack | removed; `overflow-wrap`, media `max-inline-size`, `.table-wrap` scroll | `overflow-x:hidden` breaks `position: sticky` and does not reliably stop overflow |
| `outline: none` on inputs and `summary` | `:focus-visible` ring from `--color-focus`; input `:focus` ring | never remove an outline without a replacement |
| `transition: all 0.3s` on `a, img` | removed | transitions are per-property, in components, and honour reduced motion |
| hard-coded hex inside rules (`#0088cc`, `#eee`, `#999`, `#a94442`) | every value is a token; light hex, then one `@supports light-dark()` upgrade; `color-scheme: light dark` | theming and dark mode without touching rules; native controls follow `color-scheme` |
| `!important` in `.plain` | `.table--plain` modifier, no `!important` (unused-media-print/reduced-motion exceptions only) | overrides come from the cascade, not escalation |
| per-input-type selector lists | one grouped rule excluding checkbox/radio/range/file/color/buttons | fewer lines, covers every type, stops iOS input zoom (≥16px) |
| buttons `width: 100%`, no cursor | neutral element button, `cursor: pointer`, `not-allowed` when disabled | layout belongs to app.css; modern browsers dropped the button pointer |
| links: no underline, underline on hover | **underline by default, no underline on hover** | house default when the design says nothing; see `app-css.md` |
| 14px body, 36px controls | `--text-base: 1rem`, `--control-height: 2.75rem` (44px) | iOS zoom floor; the 44px touch-target bar UI tests measure |
| heading sizes as bare em | `--text-h1…h6` tokens (rem), assignable in one line | a design gives px; map to rem once in tokens |
| flat CSS | `@layer base` + `:where()` selectors | app.css beats base.css by cascade order — "no overriding" enforced mechanically |
| float utilities (`.alignleft`…), `.hidden`, `.children` | `.flow`, `.table-wrap`, `.sr-only`, `.skip-link`; use the `hidden` attribute | floats are not a layout system |

Added since 2016, each a few lines: `box-sizing: inherit`, `margin: 0` on blocks, media `display: block`, form controls `font: inherit`, `text-wrap: balance/pretty`, `scrollbar-gutter: stable`, `text-size-adjust: 100%`, `touch-action: manipulation`, `interpolate-size`, `accent-color`, `::placeholder`, `::selection`, `dialog`, a branded `summary` chevron (SVG mask, `currentColor`), `prefers-reduced-motion`, `prefers-contrast`, `forced-colors`, print, `[hidden]` guarantee, root `isolation: isolate`.

## Anatomy (in file order)

1. **Tokens** on `:root` — colors, type scale, spacing scale, layout, radii, shadows, motion, z-index. Tailwind v4-compatible names (`--color-*`, `--font-*`, `--text-*`, `--space-*`, `--radius-*`, `--shadow-*`) so the same tokens feed `@theme` if a project later mixes in Tailwind.
2. **Reset & document defaults** — box model, hidden guarantee, block margins, body typography, selection, focus.
3. **Typography** — headings (first-child top margin removed inside containers), paragraphs, lists, links, blockquote, figures, hr, text-level semantics.
4. **Code, media, tables** — mono stack, media display rules, table chrome, numeric alignment.
5. **Forms** — inherited fonts, control sizing, focus ring, disabled states, checkbox/radio/file/range/search specifics, neutral element buttons.
6. **Native interactive elements** — `summary` chevron, `dialog`.
7. **Utilities** — the only classes in the file: `.sr-only`, `.skip-link`, `.flow`, `.table-wrap`, `.table--plain`, `.icon`.
8. **User preferences** — reduced motion, contrast, forced colors, print.

## Customizing

Change **tokens**, not rules. A project or a Figma design becomes a `:root` block in `app.css` (see `templates/app.css` §1). Dark mode: either the built-in `light-dark()` pairs (driven by `color-scheme` and the OS), or a `[data-theme]` block that redefines the same tokens (driven by a toggle) — never parallel component rules.

## Combining with other resets — never double up

- **Tailwind CSS**: its Preflight *is* a reset. Either take Preflight (and put this file's typography in `@layer base` after it), or turn Preflight off (`preflight: false` / `@import "tailwindcss" layer(theme, base, components, utilities)` without preflight in v4) and ship this file as the base. Never both resets stacked.
- **normalize.css / modern-normalize**: frozen or minimal by design; the still-relevant fixes are already in this file. Do not layer them.
- **A framework's base** (Bootstrap reboot, etc.): same rule — one reset, one typography layer, tokens in one place.

## Project contract wins

If the project already has a base stylesheet with its own file name, token names, component vocabulary, or formatting (for example a CMS theme contract of `base.css` + `style.css` with `.content-body` prose scoped rules), **that contract wins**. Adopt this philosophy as a ratchet, never a big-bang rewrite: (1) report deltas read-only, (2) gate new code, (3) migrate files on touch. Keep every token the existing templates and scripts reference defined; add new tokens alongside instead of renaming.

## Size

About 20 KB with comments, about 13 KB minified (tdewolff/minify) — comprehensive by design (forms, dialogs, preferences, forced-colors, print). A project that needs less deletes sections it does not use; if it grows well past this, something opinionated is leaking in — components belong in `app.css`.
