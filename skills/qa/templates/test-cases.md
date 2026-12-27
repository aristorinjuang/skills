# QA test cases — {{TYPE_TITLE}} — {{TARGET}} ({{DATE_ISO}})

| | |
|---|---|
| Type | {{TYPE}} |
| Focus / baseline | *(sanity focus, or regression baseline commit/report, or "—" for smoke)* |
| Tested commit | *(SHA / tag / build id)* |
| Environment | *(Local (dedicated) · Staging — base URLs/front-ends, masked hosts only)* |
| Front-ends | *(none · web (driver, viewports) · android/ios (driver, device))* |
| Planned | {{DATE_ISO}}, planner model `{{PLANNER_MODEL}}` (read-only: no traffic, no target-side spend) |
| Executor | `{{EXECUTOR_MODEL}}` — vision probe: {{VISION_PROBE}} |
| Status | plan, not run. The executor fills the **Status** column (`PASS`, `FAIL`, `BLOCKED`, `NOT RUN`, `NOT RUN (environment)`, `NOT RUN (budget)`, `NOT RUN (vision unavailable)`, `NOT RUN (device unavailable)`) |
| Findings | `docs/qa-reports/findings-ledger.md` |
| Spend caps | *(per-category + total; "no paid target calls" if none agreed)* |
| Run directory | `${XDG_RUNTIME_DIR:-/tmp}/qa/<project>/` (secrets, evidence workdir, spend ledger) |

## 1. Scope and how the inventory was built

*(Features/journeys in scope and out; sources read — code, contracts, docs, DDD artifacts; what is not deterministically testable and why it got no case.)*

## 2. Conventions

*(Host aliases with masked base URLs; identity names per persona — never secrets; auth/session mechanics per surface; success/error envelope wording ("→ 403 `plan_required`" style); named artefacts/variables (`$SITE_ID` …) and where they are recorded; evidence layout `evidence/<type>-<date>/<CASE>/` (01-… named captures, screenshots, audit JSON); async polling intervals/timeouts; metered-counter read pattern; orchestrator hand-off markers if any; UI thresholds overrides if the defaults in `references/ui-review.md` are changed.)*

## 3. Preconditions (before the run)

1. *(Stack/env facts verified by the orchestrator: dedicated test DB, catcher, sandboxes, flags.)*
2. *(Identities provisioned per persona; peer data seeded; fixtures present.)*
3. *(Baseline reads later cases compare against — counters, catalogue values, UI baseline.)*
4. *(Orchestrator hand-offs during the run, with exact markers and waited-for DONE lines.)*

## 4. Feature × persona matrix

*(Rows: features/journeys. Columns: personas. Cells: allow / deny / limited, with expected refusal code where denied. Every deny/limit cell should be covered by a case or named out of scope in §1.)*

| Feature | anonymous | free | paid/pro | admin/owner |
|---|---|---|---|---|
| | | | | |

## 5. Test cases

Priorities: **P1** = a persona cannot work without it (or money/data/access is wrong); **P2** = the rest. **Spend** column: `none`, or the paid operation kind/size (checked against the ledger before the call).

### 5.1 <Area name>

| ID | Case | P | Persona | Surface | Preconditions | Steps | Expected | Evidence | Spend | Status |
|---|---|---|---|---|---|---|---|---|---|---|
| QA-XXX-001 | | P1 | | API · UI · Mobile | | 1) …<br>2) … | | | none | NOT RUN |

*(One subsection per area/context. UI cases may live here with Surface=UI, or in §6 when numerous. Cut cases stay in the table with Status `CUT (<reason>)` decided at go/no-go.)*

## 6. UI cases

*(When a front-end exists: page/screen × persona × viewport matrix, measurable audit + screenshot evidence per case, states covered (loaded/empty/loading/error), dark/locale variants. Omit the section when there is no front-end, saying so.)*

| ID | Page/screen | Persona | Viewport/device | States | Layout claims checked | Evidence |
|---|---|---|---|---|---|---|
| QA-UI-001 | | | 360×740 · 1280×900 | loaded | no h-overflow; primary action visible; targets ≥44px | audit JSON + `01-….png` |

## 7. Coverage & estimate

*(Journeys covered; matrix cells uncovered and why; target-side spend estimate vs caps; executor batch plan (batches by area/dependency); known risks to validity.)*
