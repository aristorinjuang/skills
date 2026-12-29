# Performance — CSS/JS size, fonts, images

Load this reference for production builds, slow pages, or any "make it faster" request. A page-speed score is a means, not the goal: aim for fast first paint and small transfers, not 100/100 at the cost of design (a near-perfect score is normal once the basics below hold; chasing the last points via hacks is not).

## CSS budget

- **Two files, minified, cached**: `base.css` + `app.css` (or the project's pair) are generated to minified output by the build (`scripts/minify-css.sh`, Lightning CSS, tdewolff/minify, or the framework bundler). **Unminified sources are for development only — never ship them to production.** Never hand-edit the minified file; keep the readable source beside it (some projects keep `base.src.css` next to the served `base.css` — follow that contract).
- Keep total first-load CSS small. Remove unused selectors (coverage check), keep classes compact (only what is used), and drop dead commented-out rules from HTML/CSS (dead code is bytes).
- **Inlining**: inlining *all* CSS kills cross-page caching and inflates every HTML response. Inline only truly critical CSS (above-the-fold for the homepage) or preload the stylesheet; the default is external files with immutable/versioned URLs (`assetURL`-style hashing) and long cache headers.
- **Never** `<style>` blocks per page for shared styles, and never style attributes as a system (one-off layout measurements from a template engine are the narrow exception).

## Fonts

≤3 families, 400/700 (max one more), self-hosted woff2 subsets, `font-display: swap`, primary weights preloaded, preconnect never needed (same origin). See `typography.md`.

## Images & icons

WebP/AVIF, right sizes via `srcset`/`sizes`/renditions, width+height everywhere, lazy below the fold. Icons: inline SVG or one sprite — never per-icon requests, never icon fonts, never PNG sprites. See `icons-and-media.md`.

## JavaScript

- Minified in production, `defer` (or `type="module"`) by default, `async` only for independent scripts. No library where native/HTML5 does the job (form validation, `<dialog>`, `<details>`, disclosure patterns): every plugin is download + parse + maintenance.
- Split by route/chunk in framework apps so the first paint does not pay for the admin panel. Lazy-load heavy editors/widgets after first paint.

## Loading order

Stylesheet discovery must not serialize behind `@import` chains — link files directly in `<head>`. Third-party CSS/JS (math, highlighting, analytics) loads async/deferred after first paint, with exact pins (versioned CDN URLs, recorded in the project — never a floating tag). A non-critical stylesheet may be made non-blocking with `<link rel="preload" as="style">` plus a script-free fallback (`<noscript>` link), or by loading it from a small deferred external script — never an inline `onload` handler, which this skill's CSP rule forbids (the swap pattern needs a CSP nonce and a script; prefer the preload form).

## Measure, then cut

1. Run the project's page-speed tool against the *built* site (production build, not dev).
2. Fix in order: unminified assets shipped → oversized images → font payload → unused CSS/JS → render-blocking third parties.
3. Re-measure. Report before/after sizes; do not claim speed wins without numbers.

## Lighthouse gate (part of the build workflow)

Lighthouse is only meaningful against a **production build served over HTTP** — never a dev server or `file://`. It runs as a separate final gate *after* the UI-test loop passes (step 7 of the workflow), because UI fixes change the very payloads and layout Lighthouse measures, and performance fixes can regress visuals — so after any Lighthouse-driven fix, re-run Lighthouse **plus a UI sanity pass** on the touched pages, not the full UI loop.

- **Tool**: `scripts/lighthouse.sh` wraps a pre-installed `lighthouse` + Chrome/Chromium (detected by `scripts/check-prereqs.sh`; pinned install hint `lighthouse@13.9.1`, printed never run; sandbox-disabling flags are never used). Local/staging only in this gate — deployed-site measurement is `/web-improve-pagespeed` (`references/pagespeed.md`).
- **Baseline first** on existing projects: one read-only run during Orient, so the final report shows before/after. Skip the gate for copy-only changes.
- **Pages**: homepage + one representative per template type (article, listing, form/auth) — not every page. **Mobile preset is the gate**; desktop is reported alongside.
- **Thresholds**: Performance ≥ 90 mobile (≥ 95 desktop), Accessibility 100, Best Practices/SEO ≥ 95. **100 Performance is a stretch goal, pursued only while the remaining opportunities carry no design or accessibility trade-off** — never drop a brand font or lazy-load the hero image for points. Independent of score: LCP ≤ 2.5 s, CLS ≤ 0.1, TBT ≤ 200 ms (INP is not lab-measurable), no unminified render-blocking asset, no image without dimensions, no third-party font CDN. Lab scores vary ±2–3 points per run: judge medians of 3 runs for deployed sites; single runs locally are directional.
- **Free tier-1 check**: `assets/web-audit.js` already reports payload bytes (CSS/JS/font/image), render-blocking stylesheets, and blocking scripts on every UI-test pass — fix obvious waste there before Lighthouse ever runs.
- **Reports** land in the git-ignored evidence dir (`docs/ui-tests/evidence/`); never commit Lighthouse JSON (it embeds full-page screenshots and network URLs). Headless runs that fail with `NO_FCP` in containers/CI usually need GPU-less painting: pass `--chrome-flags="--disable-gpu"` to `scripts/lighthouse.sh` (sandbox-disabling and debugging flags are refused by the script).
