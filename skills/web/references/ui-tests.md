# UI tests — measurable + vision, fix and repeat

Load this reference after building or changing anything visible, and for `/web-ui-test`. The loop: **measure → look → fix → repeat until clean.** Creative fixes to UX/UI flaws found along the way are part of the job, not scope creep.

## Environment

- Local dev server or staging only — **never production**. Refuse production URLs/credentials and ask for the local/staging equivalent. (The one exception is measurement, not interaction: `/web-improve-pagespeed` may load public production pages read-only with Lighthouse — see `references/pagespeed.md`. UI tests never do this.)
- Tools: run `scripts/check-prereqs.sh` first (playwright-cli or the project's browser driver, node for framework apps). Install nothing without the user's consent; print pinned installs instead.

## Evidence & secrets

- Screenshots and audit JSON go to `docs/ui-tests/evidence/` in the target project — **git-ignored, never committed** (add the line to `.gitignore` when scaffolding artifacts; ask before creating `docs/` if the project has none). Lighthouse reports land there too.
- Never capture a screen that can contain a secret (catcher OTPs, token URLs, key pages); review every screenshot before sharing or attaching it anywhere.
- Audit JSON contains element text and `location.href` — test data only; if a URL ever carries a token, redact it before the JSON leaves the evidence dir.
- The summary report (scores, counts, findings) is the shareable artifact; raw evidence stays local.

## Viewports & variants

| Viewport | Why |
|---|---|
| 320×568 (stress) | below iPhone SE — catches what 375 hides |
| 375×667 (iPhone SE) | the house minimum: must not break, must stay beautiful |
| 768×1024 (tablet) | mid-range reflow |
| 1280×900 (laptop) | default desktop |
| 1920×1080 (desktop) | wide-layout stretch |

Light **and** dark (`prefers-color-scheme` emulation) whenever the project ships both. Logged-out vs the personas the product defines, when chrome differs.

## Layer 1 — measurable (ground truth)

Run `assets/web-audit.js` per page × viewport via the browser driver (`playwright-cli --raw eval`), and run the `qa` skill's `assets/ui-audit.js` too when `qa` is installed. Check the house rules mechanically:

- **Fonts**: ≤3 family slots, weights ⊆ {400, 700} (or the project's recorded budget); no third-party font CDN.
- **Scale**: font sizes on the `--text-*` scale; spacing on the 4px grid / `--space-*` tokens (repeated off-scale values are the finding, not one rounding).
- **Clickables**: `cursor: pointer`, a `:hover` rule, a `:focus-visible` rule, tap targets ≥ 44×44px (24–43px = Medium, <24px = High on primary controls).
- **Links**: text links underlined by default outside nav/button chrome.
- **Images**: `alt`, `width`/`height`, WebP/AVIF format, no oversize-without-`srcset`, lazy below the fold.
- **Icons**: no PNG icon images, no icon fonts, no emoji in controls; icon-only controls have accessible names.
- **Layout**: no horizontal overflow (`scrollWidth ≤ innerWidth + 1`), no clipped/overlapping text, body text ≥ 12px, contrast ≥ 4.5:1 (3:1 large), exactly one `h1`, `lang` set, no uncaught console errors.
- **Source lint**: `scripts/check-html.sh` for what the DOM cannot see (entities, inline styles/handlers, `javascript:` URLs, missing `rel`, Google Fonts).

CSSOM coverage is a lead, not proof (cross-origin sheets are skipped): confirm hover/focus claims on screenshots before failing a page.

## Layer 2 — vision (a model that can see)

Screenshots are judged by a **vision-capable subagent** — never by a text-only model guessing from filenames or DOM:

1. Discover the user's available models (host model listing when available). Shortlist cost-effective vision-capable models; **ask the user** (or take `<provider/model>` in `$ARGUMENTS`). Same split as the `qa` skill: cheap vision executor is fine, capability is not negotiable.
2. **Probe it first**: give the candidate `qa`'s `assets/vision-probe.png` (or any known image) and compare the answer. No probe pass → no visual verdicts; run measurable-only and say so.
3. The vision reviewer checks, per screenshot against intent: rhythm/alignment, responsive integrity (nothing essential hidden/squashed at 320–375px), text integrity (no clip/overlap/truncation), states (empty/loading/error render as designed; disabled/selected/focused distinguishable), affordance (clickables look clickable), consistency (same component, same look, every page; theme applied everywhere claimed) — and the **AI-look checklist**: mixed icon families or emoji icons, mixed radii/shadows, off-scale spacing, >3 fonts or >2 weights, Tailwind-default palette standing in for a brand, placeholder lorem ipsum, missing hover states, generic centered-hero template layout. Taste ("I prefer rounder corners") is not a finding; inconsistency and breakage are.

## Fix loop & exit criteria

1. Record findings with viewport, screenshot, measured values, and severity (Blocker = primary action unreachable/unreadable; High = overflow/overlap on key pages, <24px primary targets, missing labels; Medium = repeated off-scale spacing, low contrast secondary, broken states; Low = one-off nit).
2. Fix in the *foundation* where the flaw repeats (token, base rule, component) — not per-page patches.
3. Re-run the failing page × viewport. **Exit when no Blocker/High remains** and Medium/Low are fixed or explicitly accepted by the user.
4. Hand formal regression to the `qa` skill (`/smoke-test`, `/sanity-test`, `/regression-test`) — this loop is the builder's check, qa is the recorded gate.
5. **Then** the Lighthouse gate runs (workflow step 7, `references/performance.md`): production build over HTTP, mobile ≥ 90 with 100 as stretch. It is deliberately *after* this loop — UI fixes change what Lighthouse measures, and performance fixes can regress visuals, so a fix from either side gets re-checked by the other (Lighthouse + UI sanity on touched pages).

## Project pipelines (always, when they exist)

- Regenerate screenshots if the project snapshots UI for docs (`make screenshots`-style targets) — a stale docs screenshot is a bug.
- Update docs the project syncs with UI changes (theme/dev docs, feature catalogs) in the same change.
- Run the project's own gates (lint/format/type-check/unit tests, template render tests) after fixes.
