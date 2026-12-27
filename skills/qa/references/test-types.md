# Test types: smoke, sanity, regression

Load this reference in stages 1 and 4 to pick scope, depth, and the gate verdict. The three types share one workflow (`SKILL.md`); they differ in question, scope, and exit criteria.

---

## 1. The one-line distinction

| Type | Question it answers | Typical trigger |
|---|---|---|
| **Smoke** | Does the build stand up at all? | New build, deployment candidate, post-deploy check on staging |
| **Sanity** | Does *this* change or fix work? | A PR, a named feature, one or more `QA-F-###` findings |
| **Regression** | Did anything else break? | Release gate, after a batch of fixes, periodic full pass |

Rule of thumb: smoke is **wide and shallow**, sanity is **narrow and deep**, regression is **wide and deep (risk-pruned)**.

## 2. Scope and depth

| Dimension | Smoke | Sanity | Regression |
|---|---|---|---|
| Case volume (guide) | 15–40 cases | 20–80 in/around the focus | Full planned suite; often 60–200+ depending on product |
| Journeys | 1–2 critical journeys per persona | The changed journey end-to-end | All key journeys per persona |
| Negative/entitlement cases | Sign-in failure, one refusal per tier boundary | Refusals inside the focus + shared neighbours | Full persona × feature refusal matrix |
| State machines/rules | Happy path transitions only | Changed transitions incl. invalid ones | All transitions for changed contexts; sampled elsewhere |
| Async/paid operations | One representative call per critical async/paid path | Changed calls incl. limits/quotas/metering if touched | All metered paths in changed surface; sampled elsewhere |
| Regression neighbours | Boot/health + auth surfaces | Direct callers/callees of the change | Diff-classified surface (`references/retest.md`) |
| UI — web | Key pages at 360×740 and 1280×900; console/network errors; overflow | Focus pages at the full viewport matrix; audit + screenshots | All key pages; full matrix; compare `ui-baseline.md` |
| UI — mobile | Launch + 1 journey screenshots on the named device/driver | Focus screens at device viewport(s) | Focus + changed screens; baseline screenshots |
| Exit gate | Any P1 FAIL = build not accepted | Any FAIL inside the focus (P1 or P2) = change not accepted | Release recommendation from open Blocker/High findings |

Volumes are planning guides, not quotas. A tiny product's regression can be 30 cases; a payments platform's smoke can be 60. The planner states the chosen volume and why.

## 3. Entry criteria

| Type | Required before planning finishes |
|---|---|
| Smoke | Build/version identified; environment reachable; health endpoint or launch path known; at least one identity per critical persona (or anonymous-only product) |
| Sanity | Focus named (feature, area, commit range, PR, or finding IDs); change description or diff available; neighbours identifiable |
| Regression | Baseline known (last tested commit/report), or explicit user decision to run a full first regression; open findings list available |

Missing entry input is a stage-1/2 question, not a planner invention. In particular, a sanity run without a focus is just an expensive smoke run — ask.

## 4. Exit criteria and gate verdicts

Every report ends with exactly one gate verdict for its type:

- **Smoke — PASS / FAIL / BLOCKED.** PASS: all P1 cases pass. FAIL: any P1 fails. BLOCKED: environment/identity/tooling prevents a verdict (NOT RUN is not PASS).
- **Sanity — PASS / FAIL / BLOCKED.** PASS: focus cases pass and no P1 neighbour regresses. FAIL: a focus case fails, or a neighbour P1 regresses. Findings outside the focus that were already open are reported as carried, not as sanity failures — unless the change caused them.
- **Regression — PASS / PASS WITH RISKS / FAIL / BLOCKED.** FAIL: any fix-verification fails, or a new Blocker/High appears. PASS WITH RISKS: only carried Medium/Low items remain open. PASS: no open Blocker/High/Medium (Low/Info may remain, listed).

A verdict never upgrades NOT RUN to PASS. Budget- or environment-skipped P1 cases make the honest verdict BLOCKED (smoke/sanity) or PASS WITH RISKS at best (regression), with the gap named.

## 5. Priorities

- **P1** — a persona cannot complete a critical journey, money/data is wrong, access is wrongly granted/denied, or the build does not stand up. P1s run first and are never cut silently.
- **P2** — everything else that matters: secondary journeys, edge validation, cosmetic-but-real UI defects, less-used personas.

Cuts happen in planning, with the reason written in the case row (`CUT (budget)` / `CUT (risk)`), and the user's go/no-go covers them. During execution, budget exhaustion produces `NOT RUN (budget)`, never a deleted case.

## 6. Budgets

Two different budgets exist; do not conflate them:

1. **Agent budget** — planner is one frontier call; execution is batched executor calls. The plan estimates batches; the report records actuals when the host exposes them.
2. **Target-side spend** — paid operations the *product* performs during tests (LLM generations, image/speech calls, payment authorizations in sandbox, SMS). Recorded per case in the **Spend** column, capped in stage 3, tracked in a spend ledger under the run directory. Exhaustion → remaining spend cases are `NOT RUN (budget)`; free cases continue.

If the product meters AI usage (allowances, quotas, daily caps), that metering is itself testable surface — the planner calls it out as cases, and the executor verifies counters before/after rather than eyeballing.

## 7. Choosing when unsure

- "Just deployed / handed over — is it alive?" → **smoke**.
- "I fixed X / changed Y — did it work and not break its neighbours?" → **sanity** (name X/Y).
- "About to release — what is the overall state?" → **regression**.
- Default for a bare command with an active run: resume that run. Default with no run and no hint: ask one question with these three options.
