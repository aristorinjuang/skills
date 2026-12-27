# Plan (frontier planner subagent)

Load this reference for the **Plan** stage. Its output is `docs/qa-reports/test-cases-<type>-YYYYMMDD.md`, built from `templates/test-cases.md`, produced by a **frontier-model planner subagent** and confirmed by the user before any execution.

---

## 1. The planner subagent

Spawn the planner with the confirmed frontier model (`references/tooling-and-models.md` §3). The planner is **read-only against the target**: it reads source, docs, contracts, the Product Model, and the ledger; it sends **no traffic**, performs **no target-side paid calls**, creates **no identities**, and writes only the test-cases file (to a scratch path if the orchestrator prefers to review before placing it).

Give the planner, in its prompt:

- Test type + focus (`references/test-types.md`), tested commit, environment profile and masked base URLs/front-ends.
- The confirmed Product Model (personas, journeys, matrix, rules, surfaces, front-end drivers).
- Identity **names** per persona (never secrets), sandbox/spend-cap facts, fixture availability.
- Executor facts: model reference, vision probe result, browser/mobile driver — so UI cases are only planned on routes that exist.
- Template path and this reference.

The planner returns: the file path, case counts by area/priority, spend/batch estimate, cuts with reasons, and open questions. The orchestrator spot-checks claims (endpoints exist, IDs unique, P1 coverage real) before showing the user — a planner hallucination caught here is free; caught in execution it costs a run.

## 2. Case selection

Draw cases from every source, in this order of authority:

1. **Critical journeys** per persona (smoke P1 skeleton; sanity focus journey; regression all).
2. **Persona × feature matrix** — allow cases (happy path) and deny/limit cases (expected refusal code/message, no side effect).
3. **Business rules & state machines** — valid transitions, invalid transitions, boundaries (limits, quotas, money/allowance math, expiry/resets), idempotency/replay.
4. **API contract** — validation failures, unknown ids, malformed bodies, async job lifecycle (submit → poll → terminal state), error envelopes.
5. **Side effects** — e-mail/SMS/webhook/job/audit-line assertions via catcher/logs where the environment allows.
6. **UI surface** — per page/screen and persona: load, primary action, empty/loading/error states; layout checks from `references/ui-review.md`.
7. **Open findings** (sanity/regression) — one fix-verification case per finding ID, written so PASS means the finding is gone.
8. **Changed surface** (sanity/regression) — from the diff classification in `references/retest.md`.

Rules:

- **Expected behaviour comes from the business rule**, not from current behaviour. "The code returns 200" is an observation; the case states what *should* happen, citing the rule/doc/contract it derives from.
- One case = one verifiable claim. Split compound cases; a FAIL must point at one thing.
- Cross-user isolation cases are functional here (own vs peer data as each persona) — one request each, not an attack battery.
- Anything not deterministically testable gets **no case**, listed in §1 of the plan with the reason ("needs a failed first build", "needs a live payment key") — never a theatrical case that always NOT RUNs.

## 3. Case format

Header block (tested commit, environment, models, spend caps, status vocabulary, findings link, run directory) then:

- §1 Scope & inventory basis (incl. not-testable list)
- §2 Conventions (host aliases, identity names, auth/session mechanics per surface, envelopes/error wording, evidence naming, async polling, orchestrator hand-offs if any)
- §3 Preconditions (dedicated DB/stack flags, identities, seeds, fixtures, sandboxes, baseline reads)
- §4 Feature × persona table (or the relevant slice for sanity)
- §5 Cases by area — columns: `ID | Case | P | Persona | Surface | Preconditions | Steps | Expected | Evidence | Spend | Status`
- §6 UI cases (when a front-end exists) — same columns, plus viewport/locale/theme in Preconditions and screenshot/audit evidence named in Evidence
- §7 Coverage summary + spend/batch estimate

Case IDs: `QA-<AREA>-<nnn>` (area = short uppercase, e.g. `CORE`, `AUTH`, `BILL`, `TEAM`, `UI`). Stable within the run; sanity/regression reuse prior IDs for prior cases and allocate fresh numbers for new ones. Status starts `NOT RUN`; executor fills `PASS`, `FAIL`, `BLOCKED`, `NOT RUN (environment)`, `NOT RUN (budget)`, `NOT RUN (vision unavailable)`, `NOT RUN (device unavailable)`.

Steps are concrete enough to execute without re-deriving anything: exact method/path/body shape for API steps; exact page, control, and input for UI steps. Placeholders (`$SITE_ID`, `<peer e-mail>`) are defined in Conventions. Every writable case names its cleanup.

## 4. UI case design

For each in-scope page/screen × persona, the planner derives from `references/ui-review.md`:

- Viewports: smoke = 360×740 + 1280×900 on key pages; sanity/regression = 360×740, 768×1024, 1280×900, 1920×1080 on focus/changed pages (trim with reasons). Mobile = the device's native viewport both orientations only if the product supports rotation.
- Layers per case: measurable audit (`ui-audit.js` JSON on web), screenshot(s) for vision review, and the specific expected layout claims (e.g. "save button fully visible at 360px without horizontal scroll").
- States: loaded, empty, loading (where reachable deterministically), error (where triggerable safely), plus dark-mode/locale variants only where the product ships them.

## 5. Preconditions & safety net

The planner lists, and the orchestrator satisfies **before** execution:

- Stack/env facts (flags, sandboxes, catcher, drill/outbound safety) verified by the orchestrator, not asserted by the executor mid-run.
- Identities provisioned per persona (names §environment.md §6), peer data seeded, fixtures present.
- Baseline reads that later cases compare against (counters, catalogue values, UI baseline measurements).
- Orchestrator hand-offs: steps only the user/orchestrator may perform (restart, seed SQL on staging, device connect). The executor never performs them; it records a marker and continues with independent cases.

## 6. Estimates and cuts

- **Target spend:** per-case Spend column (paid call kind + rough size if metered) summed into the plan estimate, checked against stage-3 caps.
- **Agent batches:** group cases into execution batches (by area/dependency); estimate count so the user sees run size.
- **Cuts:** anything dropped is marked in its row with the reason before go/no-go. P1 cuts need explicit user agreement recorded in the header.

## 7. Go/no-go (user confirmation)

- [ ] Authorization, scope, type/focus recorded; environment confirmed non-production (guard re-checked)
- [ ] Tested commit recorded; baseline (commit/report/findings) named for sanity/regression
- [ ] Product Model confirmed; open questions answered or accepted as assumptions
- [ ] Planner + executor models recorded; executor vision probe PASS (UI runs)
- [ ] Tools present for every planned surface (browser/mobile driver, catcher)
- [ ] Identities provisioned per persona; peer data + fixtures ready
- [ ] Safety net: dedicated DB/infra verified, cleanup path per writable case, spend caps + ledger ready
- [ ] Case list reviewed: P1s cover critical journeys; cuts explicit; estimates within caps
- [ ] User knows not to touch the environment during execution; stop conditions/contact known
- [ ] Every stop/restart/restore remains the user's action

All boxes ticked **and** the user confirms → stage 5. Until then `state.md` stays Stage 4, Status *Waiting on the user*, `Waiting on` = the confirmation. Record the planner/executor model references and the confirmed case-file name in state when advancing.
