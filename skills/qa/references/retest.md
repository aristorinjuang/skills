# Retest: sanity verification & regression delta

Load this reference for **sanity** runs driven by fixes/changes and for **regression** runs. The goal in both: verify what changed, rerun what it could affect, add what's new — never repeat untouched surface on autopilot.

---

## Triggers

- "I fixed QA-F-004 and QA-F-009." → sanity `verify`
- "This PR changes checkout." → sanity with focus, or regression if release-gating
- "We released — full check." → regression
- "Pentest/QA it again." → regression with delta from the last tested commit

## 1. Read the baseline

- `findings-ledger.md` — open findings and `Fixed (pending verification)` items.
- The last `report-*.md` — tested commit, gate verdict, case statuses.
- The last `test-cases-*.md` — personas, conventions, case IDs (stable; reuse them).
- `ui-baseline.md` — page × viewport measurements to diff against.

No baseline at all (no prior report/commit)? There is nothing to delta: say so, and run the requested type as a first full pass (smoke-level breadth for sanity, full regression otherwise).

## 2. Compute the delta

With git:

```bash
git diff --stat <last-tested-sha>..HEAD
git diff --name-only <last-tested-sha>..HEAD
```

Map changed files to surface:

| Changed | Meaning | Retest |
|---|---|---|
| routes, handlers, resolvers | endpoints added/changed | regression cases for those endpoints + new cases |
| domain services, migrations, config schema | rules/data model changed | transition/boundary cases; fresh baseline reads |
| auth, entitlement/plan, quota code | who may do/pay what changed | persona × feature refusal matrix for touched features |
| prompts, model calls, metering | AI behaviour/costs changed | spend-counter cases + happy/refusal paths |
| web pages, components, CSS, i18n | UI changed | UI cases for those pages; baseline diff |
| mobile screens/build config | app surface changed | device screenshot cases for those screens |
| lockfiles, CI | supply chain | smoke-level boot/health confirmation (deep security review is the pentest skill's job) |

Without git: ask the user what changed (features, endpoints, pages, finding IDs). File times and the changelog help; say in the plan that the delta came from the user, not a diff.

## 3. Classify

| Bucket | What goes here | Action |
|---|---|---|
| **Fix verification** | Findings marked fixed, or whose code the diff touches | Re-run each finding's fix-verification steps (`references/reporting.md` §5) |
| **Regression** | Cases whose surface the diff touches | Re-run those cases (same IDs) |
| **New surface** | New endpoints, features, pages, screens, personas | New cases — planner frontier-drafts them like any case |
| **Carried forward** | Untouched surface | Do not run; list as "not retested — unchanged" |

Sanity focuses buckets 1–3 around the named focus (plus direct neighbours); regression takes all four buckets, with risk-based pruning only via explicit planned cuts (`references/planning.md` §6).

## 4. Prepare

Scaffold the run normally (`scripts/new-run.sh --type sanity|regression --reset-state`); set `state.md`: Type, Focus (finding IDs / change / baseline), `Previous report`, tested commit. Stages 2–3 re-apply in miniature: environment re-guarded, identities re-checked, models re-confirmed (resume rules in `references/start-and-resume.md` §3), new dump/baseline on a new commit locally.

The **planner** (frontier subagent) builds the delta case list from §§1–3 — it does not re-plan the whole product. Its output still goes through user go/no-go.

## 5. Run and report

- Executor runs verification + regression + new cases; carried-forward cases are listed, not run.
- Report header links the previous report; §9 delta table: **Fixed** (verified), **Still present**, **Reopened**, **New**, **Carried forward**.
- Ledger: verified fixes → `Verified fixed`; still-present → `Reopened`; new FAILs get fresh `QA-F-###` IDs.
- UI: diff measurements against `ui-baseline.md`; update the baseline from this run's audit/screenshots and say so in the report.

## 6. Status model (ledger)

See `references/reporting.md` §7. Test-case IDs stay stable across runs; a case whose expected behaviour legitimately changed (rule revised) is re-planned with the new expectation noted in the case file — its ID stays, its history is in the reports.
