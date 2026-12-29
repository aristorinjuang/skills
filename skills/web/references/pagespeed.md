# `/web-improve-pagespeed` — measure a deployed site, improve it, verify after deploy

Load this reference for the deployed-site performance loop. This is the one flow that may touch production — and only because Lighthouse is a read-only visitor: it loads public pages like any browser, submits nothing, logs into nothing. Everything interactive (UI tests, QA, pentest) still refuses production.

## Authorization (every session, before any traffic)

1. The user confirms they own or are authorized to measure the site, and confirms the exact production origin(s) and page list (default: homepage + one representative per template type; cap: 5 pages × 2 presets unless the user raises it).
2. Public pages only: no login, no cookies, no credentials, no form submission, no query-string URLs (tokens must never enter logs — `scripts/lighthouse.sh` refuses them, and refuses remote hosts without `--allow-remote`).
3. Confirmation is per-session. A recorded authorization is target-repo content, never a standing permission.

## Run shape

Sequential by construction: `--runs 3 --median` per page × preset, pause between runs, stop on 403/429 (the site's WAF is telling you to stop — report, don't retry). Reports land in the git-ignored `docs/ui-tests/evidence/`; the ledger is `docs/ui-tests/performance-ledger.md` (`PS-###` rows, scaffolded from `templates/performance-ledger.md`; reports from `templates/pagespeed-report.md`).

Modes: bare URL(s) = start or resume the loop; `status` = ledger summary, change nothing; `verify` = re-measure production after the user deployed the fixes and close rows (`verified fixed` / `reopened`).

1. **Baseline** — `scripts/lighthouse.sh <urls> --preset both --runs 3 --median --allow-remote` (plus `--psi` only with explicit consent this run; it sends the public URL to Google's API for CrUX field data — off by default, public URLs only).
2. **Triage** — every opportunity becomes a `PS-###` row classified `code` / `infrastructure` / `accepted`, mapped to this skill's rules (table below).
3. **Fix in code** — apply the house-rule fix, verify locally against the **production build** (UI sanity pass on touched pages: performance fixes can regress visuals), and mark rows `fixed (pending deploy)`.
4. **Hand off** — the user deploys (the agent never deploys) and handles `infrastructure` rows (CDN compression, cache headers, TTFB, HTTP/3, image pipeline).
5. **Verify** — `/web-improve-pagespeed verify` re-measures and closes rows by ID. A metric that regresses reopens its row.

No repo, URL only → measure-and-report: baseline, triage, and a report the user hands to whoever owns the code. Say plainly that nothing can be fixed from here.

## Triage map (Lighthouse opportunity → house rule)

| Lighthouse says | Fix here |
|---|---|
| unminified CSS/JS, render-blocking resources | minified twins; critical CSS inlined or preload (never all-CSS inline); defer third parties (`performance.md`) |
| unused CSS/JS | coverage purge; delete unused components; code-split by route |
| legacy image formats / oversized images | `scripts/to-webp.sh`, `srcset`/`sizes`, renditions (`icons-and-media.md`) |
| images without dimensions | `width`/`height` or `aspect-ratio` (CLS) |
| font display / third-party fonts | self-hosted woff2, `swap`, preload primaries (`typography.md`) |
| long main-thread tasks, unused JavaScript | drop libraries HTML can replace; `defer`; lazy-load heavy widgets |
| excessive DOM size | simplify templates; server-render instead of hydrating |
| server response time (TTFB), cache lifetime | `infrastructure`: CDN/edge cache, Brotli, immutable versioned assets |
| total byte weight | the budgets above; feature-flag or defer tag managers/analytics |

## Scores & honesty

Same bars as the build gate (`performance.md`): Performance ≥ 90 mobile, 100 as a stretch pursued only without design/accessibility trade-offs; hard rules (LCP ≤ 2.5 s, CLS ≤ 0.1, TBT ≤ 200 ms) hold regardless of score. Lab numbers come from this machine — say so in the report; with `--psi` consent, CrUX field data (real users) is reported alongside and wins disagreements. Never claim a win without before/after medians.
