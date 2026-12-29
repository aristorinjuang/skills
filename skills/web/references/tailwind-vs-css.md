# Tailwind CSS vs hand-written CSS — decide per project

Load this reference when a project has no CSS decision yet, or when someone proposes adding Tailwind. The user's preference wins after the suggestion; an existing project's contract wins over both.

## Decision matrix

| Signal | Hand-written CSS (this skill) | Tailwind CSS |
|---|---|---|
| A designer shipped a design (Figma) | **Yes** — pixel-perfect against tokens and BEM; utility classes fight the design's component model | Only via the project's own token mapping, and usually worse |
| Many custom styles, brand components, editorial typography | **Yes** | Utilities repeat everywhere; `@apply`/components layer recreates CSS with extra steps |
| No design, internal/admin panel, rapid iteration | Either — CSS still wins on compactness | **Yes** — speed of composition, no naming burden |
| Content/SEO pages, CMS themes, email-adjacent HTML | **Yes** — small, readable HTML; classes survive into generated content | Long utility strings bloat HTML and leak into CMS content / generated HTML |
| Team already fluent, design system exists as utilities | Follow the project | Follow the project |
| Static site / single binary / no Node build | **Yes** — two files, `make css`-style minify | Needs a Node build step |

The deciding question is not "which is better" but "where do the styles live": Tailwind puts them in the HTML (many classes per element, hard to read in templates and generated content, impossible in CMS-authored HTML); BEM CSS puts them in the stylesheet (compact HTML, reusable by content and generators). For public, designed, content surfaces, CSS wins. For undesignated internal tooling, Tailwind's speed can win — and even there, compact component CSS (`.btn`, `.form-control`) is the alternative to beat.

## If Tailwind is chosen

- **One reset only.** Tailwind's Preflight is a reset: either use it and put base.css typography in `@layer base` after it, ignore this skill's reset half, or disable Preflight and ship `templates/base.css` as the base. Never stack two resets.
- **Tailwind v4**: define the theme in CSS with `@theme { --color-primary: …; --font-sans: …; --text-base: …; }`. The token names in `templates/base.css` are chosen to map 1:1 (`--color-*`, `--font-*`, `--text-*`, `--space-*`, `--radius-*`, `--shadow-*`), so a project can start from base.css values and feed both.
- Keep the typography budget (≤3 families, 400/700) and the component vocabulary in `@layer components` for anything repeated 3+ times. Utility soup repeated verbatim is a component asking to exist.
- Production CSS is generated/minified by the build; never ship the dev build.

## Hybrid recipe (common landing spot)

1. `base.css` (this skill) as the only reset + typography, in `@layer base`.
2. Tailwind utilities for layout spacing in app code.
3. Brand components (`.btn`, `.card`, `.field`) as component classes over tokens.
Result: designed surfaces stay consistent and CMS-safe; app code gets utility speed. Document the split in the project README so the next contributor does not pile resets on either side.
