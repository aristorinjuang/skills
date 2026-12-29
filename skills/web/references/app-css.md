# app.css — project styles over the foundation

Load this reference when writing layout or component CSS. The starter is `templates/app.css`.

## Structure (ITCSS-lite, in this order)

1. **Theme tokens** — the project's brand over base.css defaults, from the design (Figma variables map 1:1). This is the only place raw brand values belong.
2. **Layouts** — page chrome and regions: `.container`, header, footer, sidebar, grids.
3. **Atoms** — smallest pieces: `.btn`, `.form-control`, `.badge`/`.tag`, `.alert`.
4. **Molecules** — atoms composed: `.field`, `.card`, `.pagination`.
5. **Organisms** — larger composed regions: `.nav`, `.table`, `.modal`, post grids.
6. **Pages** — page-specific sections only.
7. **Utilities** — single-purpose helpers (`.stack`, `.cluster`, `.truncate`), loaded last.

Atomic order is also the build order: an organism is never styled before its atoms exist. This mirrors how component folders are organized in framework projects (`atoms/ → molecules/ → organisms/ → views/pages`).

## Naming

- **BEM**: `.block`, `.block__element`, `.block--modifier`. State classes with `is-` (`.is-active`, `.is-current`, `.is-disabled`), matching common CMS/theme vocabularies.
- Reuse the vocabulary the project already ships (`.btn`, `.form-control`, `.alert--error`, `.container`, `.tag` are the conventional names in templates and CMS themes). Renaming the vocabulary breaks generated content and scripts that target it — extend it instead.
- One class, one job. A class named after appearance (`.red-box`) rots; name it after role (`.alert--error`).

## Rules that keep pages consistent

- **Tokens only** in components: colors, spacing, radii, shadows, type sizes, z-index. A raw hex or px in a component is a future inconsistency.
- **Logical properties** (`margin-inline`, `padding-block`, `inset-inline-start`, `text-align: start`) so RTL layouts come free.
- **Mobile-first**: base styles for small screens, `@media (width >= 40rem)` / `48rem` / `64rem` ranges above. Avoid desktop-first `max-width` blocks scattered through components; one responsive section per component is acceptable in existing projects.
- **State order**: default → `:hover` → `:focus-visible` → `:active` → `:disabled`. Every clickable element gets a hover state and `cursor: pointer`; interactive elements get a visible `:focus-visible` (base.css provides the default ring — never remove it without a replacement).
- **Transitions are per-property** (`background-color`, `border-color`, `color` with token durations) — never `transition: all`, and nothing animates layout properties (`width`, `height`, `margin`) when a transform will do.
- **No `!important`** in components. If you need it, the layer or specificity is wrong — fix that instead (base.css is in `@layer base` precisely so this is rarely necessary).
- **Dark mode = token swap**, not duplicated component rules. Redefine the `--color-*` tokens under `[data-theme="dark"]` (or rely on `light-dark()`).

## Links

Default (design says nothing): **underlined, no underline on hover**, underline offset 0.15em, link color from `--color-link` (a text-safe ink, *not* necessarily the brand fill color — brand cyan `#22d3ee` on white is ~1.8:1 and fails contrast as text). Chrome links (nav, footer, logo, card titles, buttons) drop the underline and signal hover with color or weight instead. If the design or the project's existing contract says otherwise, follow it — consistency with the shipped site beats this default.

## Formatting

Follow the project's formatter/linter config first (`.editorconfig`, Prettier, stylelint — many projects use 2 spaces, no semicolons in JS, 100 columns). With no project config, use the WordPress CSS Coding Standards the house style is built on: tabs, one selector per line, lowercase short hex when equal, zero without units, declarations alphabetical-ish within a rule is *not* required — logical grouping (layout → box → typography → visual) is. Comments explain *why*, never restate the rule.

## Compactness — ship only what is used

- Delete example components you do not use. Unused CSS is dead weight on every page.
- Before release, check coverage (browser DevTools coverage panel, or a purge step in the build) and remove selectors nothing matches.
- Combine per page is fine; globally, prefer two files (`base` + `app`, or the project's names) over forty small ones — HTTP/2 made splitting cheap, but request waterfalls and cache fragmentation still cost. One rule: **the pair stays reviewable** (see `performance.md`).

## Development vs production

Author the readable source; generate the minified build (`scripts/minify-css.sh` or the project's build). Never hand-edit the minified file, and never ship the unminified source to production. Keep source and minified twin in the repo together where the project's build expects them (some CMS themes embed both: readable `.src.css` beside the served minified file — follow that contract when it exists).
