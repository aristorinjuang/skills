# UI baseline — {{TARGET}}

> Page/screen × viewport measurements captured by a QA run, for regression diffing (`references/ui-review.md` §7). Updated only by a run whose report says so — never silently mid-run. Values come from `assets/ui-audit.js` (web) or hierarchy/driver dumps (mobile); screenshots live under the capturing run's evidence dir and are linked from its report.

| Page / screen | Persona | Viewport / device | h-overflow px | Small targets (<44px) | Off-scale spacing (top values) | Tiny text (<12px) | Low contrast (samples) | Missing labels/alt | Screenshot |
|---|---|---|---|---|---|---|---|---|---|
| *(example row — replace)* `GET /dashboard` | paid | 1280×900 | 0 | 0 | — | 0 | 0 | 0 | `evidence/<run>/<CASE>/01-dashboard.png` |

## Capture notes

- Audit tool/version: `assets/ui-audit.js` (qa skill) via playwright-cli.
- Capture date / run: {{DATE_ISO}} — *(report link)*
- Threshold overrides (if any): *(defaults per `references/ui-review.md` §1, or the product's spacing scale/tokens)*

## Changelog

- {{DATE_ISO}} — Baseline created by <report>.
