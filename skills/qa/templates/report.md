# QA report — {{TYPE_TITLE}} — {{TARGET}} — {{DATE_YYYYMMDD}}

| | |
|---|---|
| Report ID | {{TYPE}}-{{DATE_YYYYMMDD}} |
| Date | {{DATE_ISO}} |
| Type | {{TYPE}} |
| Tested version | *(commit SHA / tag / build id)* |
| Environment | Local (dedicated) · Staging — *(masked base URLs)* |
| Front-ends | *(none · web · android · ios — drivers/devices)* |
| Test cases | `test-cases-{{TYPE}}-{{DATE_YYYYMMDD}}.md` |
| Planner / Executor | `{{PLANNER_MODEL}}` / `{{EXECUTOR_MODEL}}` (vision probe: {{VISION_PROBE}}) |
| Previous report | *(link, or "None")* |
| Status | Draft · Final |

> No credentials, tokens, cookies, OTPs, or personal data belong in this report. Run `scripts/redact.sh --check docs/qa-reports` before finalizing.

## Gate verdict

**(PASS · PASS WITH RISKS · FAIL · BLOCKED)** — *(one sentence: the deciding cases. Per `references/test-types.md` §4.)*

## 1. Executive summary

- Counts: **X PASS · Y FAIL · Z BLOCKED · W NOT RUN** of N cases (NOT RUN reasons: environment a · budget b · vision c · device d).
- Findings: **B Blockers · H High · M Medium · L Low** open after triage.
- *(Two or three sentences: what stands, what hurts, what was not covered.)*

## 2. Scope & environment

| | |
|---|---|
| Authorized by | |
| In scope | *(features, personas, surfaces, focus/baseline)* |
| Out of scope | |
| Environment notes | *(dedicated DB/infra facts, sandboxes, catcher, devices)* |
| Personas used | *(identity names only)* |
| Limitations | *(missing tools/models/vision/devices/identities — cross-ref §7)* |

## 3. Results by area

| Area | Cases | PASS | FAIL | BLOCKED | NOT RUN | Note |
|---|---|---|---|---|---|---|
| | | | | | | |

## 4. Findings

### 4.1 Summary

| ID | Title | Case | Severity | Status | Persona · Surface |
|---|---|---|---|---|---|---|
| QA-F-xxx | | QA-…-nnn | | Open | |

### 4.2 Finding details

*(One block per finding — grouped cascades share a root-cause heading with their IDs listed. Template per finding:)*

#### QA-F-xxx — <title> (<Severity>)

- **Case / persona / surface:** QA-… · `qa_…` · API `POST /…` (or web page @360×740 / Android screen)
- **Expected:** *(rule/contract/threshold, with its source)*
- **Actual:** *(observed status/code/values; UI: measured numbers + screenshot)*
- **Steps:** 1) … 2) … 3) …
- **Evidence:** `evidence/<type>-<date>/<CASE>/…`
- **Likely root cause:** *(component/endpoint/`file:line`, or "unknown — suspected …")*
- **Fix verification:** *(the exact steps a sanity run will re-execute)*

## 5. UI findings roll-up

*(Page/screen × viewport/device grid: worst issue per cell, link to §4 IDs. Baseline deltas vs `ui-baseline.md` when this is a regression/sanity retest. "No front-end tested" with reason when applicable.)*

## 6. Spend

| Category | Planned | Actual | Cap | Remaining |
|---|---|---|---|---|
| *(e.g. generations / images / payment auths in sandbox)* | | | | |

*(Agent batches used, when the host reports them.)*

## 7. Limitations & not tested

*(NOT RUN/BLOCKED cases with reasons; unprovisioned personas; unavailable vision/device/driver; areas excluded by scope; flakes observed.)*

## 8. Cleanup & end state

*(Created data deleted; mutated state restored to baseline (proof read); explicit leftovers with IDs/paths; stack/secrets disposition.)*

## 9. Delta from previous report

*(Sanity/regression only: Fixed-verified · Still present · Reopened · New · Carried forward (not retested). Omit for a first smoke.)*

## 10. Recommended next step

*(Fix order for Blockers/Highs, then the exact follow-up invocation, e.g. `/sanity-test verify QA-F-…` or `/regression-test`.)*
