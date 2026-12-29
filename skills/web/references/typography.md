# Typography — the font budget and the scale

Load this reference when choosing fonts or changing type tokens. Typography plus the theme is what makes every page look like one site; without it, pages drift and the CSS becomes overrides all the way down.

## The budget (hard rules)

| | Budget |
|---|---|
| Families | **1–3 total.** Default 2 (body + headings). 1 is legitimate (system stack or one family) for internal tools and admin panels. The third slot is mono/code. More than 3 slows every page. |
| Weights | **400 and 700 by default.** At most one more (usually 600) when a design system truly uses it and the project contract already ships it. A variable font file makes this a *usage* budget, not a download budget — audit what renders, not what is declared. |
| Italics | Only when the design uses them (blockquote, captions). An italic face is another file. |
| Style | `font-display: swap`; subset to shipped scripts (latin `unicode-range`); woff2 only. |

The audit (`assets/web-audit.js`) counts primary families on text elements (the system stack counts as one slot) and the weights actually rendered; it flags anything outside the budget. Project overrides: `data-web-audit-max-families`, `data-web-audit-weights` on `<html>`.

## Self-host, don't rent

- **Self-host custom fonts.** A third-party font CDN adds DNS + TLS + a render-blocking stylesheet, leaks visitor IPs to a third party (a German court ruled dynamic Google Fonts a GDPR violation in 2022), and fails offline. Ship the woff2 with the site, subset, license file beside it.
- **The system stack is a feature, not a fallback.** `system-ui, -apple-system, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif` downloads zero bytes, never shifts layout, and looks native everywhere. Use it whenever there is no brand font — admin panels especially.
- Declare with `@font-face` (see `templates/fonts.css`), **preload the primary weights** in `<head>` (`<link rel="preload" as="font" type="font/woff2" crossorigin>`), and add CLS-safe fallback metrics (`ascent-override`, `descent-override`, `size-adjust`) measured from the real font.
- Keep webfont loading out of `@import` chains — they serialize stylesheet discovery and delay first paint. `@font-face` lives in the base stylesheet or its own file, loaded directly.

## The scale

- Sizes come from tokens (`--text-xs … --text-4xl`, `--text-h1 … h6`), not one-off px. A design's px values map to rem once, in the token block.
- Body text ≥ 1rem (16px): smaller inputs trigger iOS auto-zoom, and smaller body text fails readability. Secondary/meta text via `--text-sm`; nothing below `--text-xs` (12px).
- Headings: bold (700), tighter leading (`--line-height-heading` ≈ 1.25), `text-wrap: balance`. Body leading 1.5–1.6 unitless (never em — em inherits as a fixed length).
- Measure: prose columns 45–75ch (`--content-width`), wide layouts up to `--max-width`. Long lines are a typography bug, not a design choice.
- Fluid type (`clamp()`) is welcome for display sizes only (hero `h1`), where the design intends it; the token still owns the value so audits stay mechanical.

## Where to define it

Once, in `base.css` tokens — body, headings, links, lists, tables, forms, blockquote, captions, code (`--font-sans`, `--font-heading`, `--font-mono`, `--text-*`). Components reference the tokens; they never redeclare a font family. If a component needs a different voice (a display face on the homepage hero), that is a deliberate, counted use of the family budget — say so in the report.
