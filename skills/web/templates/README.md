# Web starter — templates

Static starting point for a website or web app front-end. Copy the files
into a new project (or use `scripts/new-web.sh <dir>`), open
`index.html`, and delete what you do not use.

| File | Role |
|---|---|
| `base.css` | Reset + typography, set once for every page. Loaded first. |
| `app.css` | Project theme tokens, layouts, and components (Atomic Design order). |
| `fonts.css` | Optional self-hosted `@font-face` patterns. Not linked by default. |
| `index.html` | Typography specimen: every base element, form control, and component. |
| `app.js` | Specimen wiring only (dialog open/close), loaded with `defer`. |

## How to use

1. Link `base.css` then `app.css` in `<head>` (development: unminified;
   production: the minified build output of the same sources).
2. Set the brand in the token block at the top of `app.css`
   (colors, `--font-sans`, `--font-heading`, `--font-mono`).
3. Delete unused example components from `app.css`.
4. Replace the specimen image with real WebP renditions
   (`scripts/to-webp.sh`) and keep `width`/`height` on every `<img>`.
5. Serve locally, then run the UI tests from `references/ui-tests.md`
   (viewports 320 / 375 / 768 / 1280 / 1920, light and dark).

Font budget: 1–3 families (body, headings, mono), weights 400 and 700
by default. The default `--font-sans` is the system stack — zero
downloads, zero layout shift. Add a self-hosted font only with a design
reason, using `fonts.css` as the pattern.

If the project already has written front-end rules (file names, tokens,
formatting, template contracts), those win over this starter — see
`references/base-css.md` ("Project contract wins").
