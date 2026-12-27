# UI review

Load this reference whenever a front-end is in scope (stages 4–6). UI verdicts rest on two independent layers: **measurable** checks (ground truth) and **visual** review of screenshots by the vision-capable executor. A finding cites at least one; a screenshot alone never overrides a measurement, and a measurement alone never claims a layout "looks right".

---

## 1. Measurable layer (web)

Run `assets/ui-audit.js` in the page (via the browser driver's eval, e.g. `playwright-cli --raw eval`) after load settles, per page × viewport. It returns JSON: overflow, off-scale spacing, small tap targets, tiny text, clipped text, overlapping text blocks, low-contrast samples, missing alt/labels, heading/`lang` issues, suspect zero-transfer resources. The executor records the JSON as evidence and turns threshold breaches into findings with the numbers attached.

Default thresholds (the planner may tighten/loosen per product conventions — record overrides in the test-cases Conventions):

| Check | Default bar | Notes |
|---|---|---|
| Horizontal overflow | `scrollWidth ≤ innerWidth + 1` | Intentional internal scrollers (tables/carousels) exempt if they don't push the page |
| Clipped text | no leaf text element with `scrollHeight > clientHeight + 2` under `overflow:hidden` | `text-overflow: ellipsis` on single-line labels is acceptable when the full value is reachable |
| Tap targets | ≥ 44×44 CSS px for primary interactive elements | WCAG AA floor is 24px; 44px is this skill's default — flag 24–43px as Medium, < 24px as High |
| Spacing scale | margin/padding/gap values on the product's scale; default 4px grid (0,4,8,12,16,20,24,32,40,48…) within ±2px | Prefer the product's design tokens if CSS variables define a scale; report repeated off-scale values, not one-off rounding |
| Body text size | ≥ 12px for content; ≥ 11px only for secondary/meta text | Flag < 12px content text |
| Contrast | ≥ 4.5:1 normal text, ≥ 3:1 large text (≥ 24px / 18.66px bold) | Audit approximates background by ancestor walk; verify flagged items on the screenshot (gradients/images can false-positive) |
| Accessibility basics | every image has alt (or `alt=""` decorative), every control has an accessible name, exactly one `h1`, `lang` set, focus visible | Missing focus outline on interactive elements is a finding |
| Motion/layout stability | content present after bounded load wait; no late pop-in shifting asserted elements | Re-audit after fonts/images settle before claiming overlap |
| Console/network | no uncaught console errors; no failed first-party requests on asserted pages | Third-party/ads noise: record, don't fail the case on it alone |

## 2. Visual layer (all front-ends)

The vision executor opens each evidence screenshot and checks, against the case's Expected column:

- **Rhythm & alignment** — margins/paddings consistent; edges align; cards/rows don't drift; sticky headers/footers don't cover content.
- **Responsive integrity** — nothing essential hidden, squashed, or pushed off-screen at 360px; navigation usable; tables scroll within their container instead of breaking the page; at desktop widths content doesn't stretch unreadably or leave broken gaps.
- **Text integrity** — no clipped, colliding, or overlapping text; no unexpected truncation; long words/numbers/localized strings fit.
- **States** — empty, loading, and error states render as designed (not blank screens, spinners forever, or raw error dumps); disabled/selected/focused states are distinguishable.
- **Affordance** — tappable things look tappable; primary action obvious; icons have labels where meaning isn't universal.
- **Consistency** — same component looks/behaves the same across pages; theme (light/dark) applied everywhere claimed.

Subjective taste ("I prefer rounder corners") is **not** a finding. Inconsistency, breakage, illegibility, and unusable-by-mistake layouts are.

## 3. Viewports & variants

| Context | Default matrix |
|---|---|
| Web smoke | 360×740 (small phone) + 1280×900 (laptop) on key pages |
| Web sanity/regression | + 768×1024 (tablet) + 1920×1080 (desktop) on focus/changed pages |
| Mobile | Device native viewport; both orientations only if rotation is supported |

Variants when the product ships them: dark mode (emulate `prefers-color-scheme` or use the in-app toggle — a missing dark theme is a finding only if the product claims one), each locale route (long translations expose overflow first), and logged-out vs each persona's chrome.

## 4. Mobile specifics

- Safe areas: content clear of notch/home-indicator/gesture bars.
- Keyboard: opening the keyboard doesn't cover the field being typed in or the submit action.
- Dynamic type / font scaling: layout survives the OS large-text setting where the product claims support.
- Android back behavior and iOS swipe/search conventions on asserted flows.
- WebView screens: run the measurable audit inside the WebView where the driver allows; otherwise visual-only, recorded as such.

## 5. Severity for UI findings

- **Blocker** — primary action unreachable/unusable at a default viewport; content unreadable; layout pushes the core journey off-screen.
- **High** — horizontal page overflow on a key page; overlapping/clipped text on asserted content; tap targets < 24px on primary controls; missing labels on primary controls.
- **Medium** — off-scale spacing repeated across a screen; low contrast on secondary text; broken empty/loading/error state; 24–43px targets on secondary controls.
- **Low** — one-off alignment/spacing nit; cosmetic inconsistency that doesn't impede use.

## 6. False-positive guards

- Wait (bounded) for load, fonts, and images before auditing/screenshot; re-check flagged overlaps on the screenshot before reporting.
- Fixed/sticky overlays, modals, tooltips, and deliberate layering (badges on avatars) are not "overlaps" — the audit returns rects/classes so the executor can tell.
- Canvas/WebGL/map content can't be text-audited; visual review only, noted.
- The audit's ancestor-walk contrast is approximate over gradients/images — confirm on pixels before failing.
- Hide scrollbars/`100vh` mobile-browser chrome differences: judge the app viewport the driver reports.
- Zero-transfer entries in the audit's `suspectResources` are leads, not failures (cached/cross-origin responses report 0 transferred bytes constantly) — confirm any claim through the driver's network log before failing a case on it.

## 7. Baselines (regression)

First regression/sanity run that audits a page records measurements into `docs/qa-reports/ui-baseline.md` (page × viewport × metric summary + the reference screenshot). Later runs diff: new overflow, target shrinkage, spacing drift, or contrast regressions become findings even if the page "still looks fine" — and fixed findings close against the same table. Baseline updates happen only in a run whose report says so; never silently overwrite a baseline mid-run.
