# Icons & media — SVG, WebP, right sizes

Load this reference for images, icons, and embedded media.

## Icons

- **SVG only.** One family per project (Tabler, Lucide, Heroicons, Phosphor, or the design's own set). Never icon fonts (a font download to draw a glyph, blocked until loaded, inaccessible), never PNG icons (blurry at retina, unthemeable), never emoji as icons (renders differently per platform — the fastest way to look AI-generated and unprofessional).
- **Branded, not default:** use the project's icon set or the design's icons, in one stroke width and corner style. Mixed sets (one outline, one filled, one emoji) are an instant quality tell.
- **Load only what is used:** inline the handful you need, or one `<symbol>` sprite + `<use>`. Size with the `.icon` utility (`1em`, inherits `color` via `currentColor`); `aria-hidden="true"` on decorative icons, with a text/`aria-label` name on icon-only controls.
- Icon-only buttons need an accessible name (`aria-label`) and a hover state — an unlabeled glyph is a finding in UI tests.
- If a design ships an icon kit, embed/export its SVGs rather than tracing lookalikes. If the project uses a component library of icon components (Heroicons as Vue/React components, for example), keep that — one family, used consistently.

## HTML entities, not raw symbols

In HTML source, write `&copy;` `&mdash;` `&hellip;` `&rarr;` `&larr;` `&middot;` `&nbsp;` — never the raw character — so files stay ASCII-safe, diff-clean, and encoding-proof (generated CMS content and template output included; the server-rendered copy you author follows the same rule). This is a *source* rule: the DOM cannot see entities, so `scripts/check-html.sh` enforces it. Exceptions: prose content authored in a CMS/editor (UTF-8 is fine there) and code samples.

## Images

- **WebP minimum; AVIF where it is actually smaller.** PNG only for transparency-critical art or required formats (apple-touch-icon, favicon fallbacks, og images). Convert with `scripts/to-webp.sh` (writes new files beside originals, never overwrites).
- **Right size per slot:** `srcset` with width descriptors + a correct `sizes` attribute, or `<picture>` with a mobile source. Never serve a 1920px hero to a 375px phone. A rendition pipeline (thumbnail variants like `_thumb`/`_medium`/`_large`) is the CMS-scale version of the same rule — use the project's if it has one.
- **Always `width` and `height`** (or CSS `aspect-ratio`) on content images: reserves space, kills layout shift, and the audit flags missing dimensions.
- `alt` on every content image (empty `alt=""` only when truly decorative); `loading="lazy"` below the fold, `fetchpriority="high"` + preload only for the one hero image.
- Compress at export (quality ~75–82 for photos). An uncompressed screenshot or photo dump undoes every other performance rule.
-/logos and brand marks: SVG master; WebP/PNG renders are distribution copies, sized to their slots (see any brand guideline: clear space, minimum size).

## Audio/video/embeds

- Native `<audio>`/`<video>` with `controls`, a poster (WebP), and captions track where speech matters. No autoplay with sound.
- Third-party embeds (maps, players) load lazily; reserve their box with `aspect-ratio` so late loads never shift content. Editor-authored embeds live behind the project's sanitizer/allowlist — never inject raw iframes from generated content.
