# Report

Load this reference for the **Report** stage. Its outputs are `docs/qa-reports/report-<type>-YYYYMMDD.md`, updated case statuses, and an updated `findings-ledger.md`. The orchestrator writes these from executor batch results — executors supply verdicts and evidence, not prose reports.

---

## 1. Where it lives

```
docs/qa-reports/
├── state.md                        active run record (resume)
├── findings-ledger.md              every QA-F-### finding, ever, with status
├── test-cases-<type>-YYYYMMDD.md   the confirmed plan; Status column filled by execution
├── report-<type>-YYYYMMDD.md       the run report — one per run
├── ui-baseline.md                  page × viewport measurements (regression diff)
└── evidence/<type>-YYYYMMDD/<CASE>/ captures + screenshots, redacted; git-ignored
```

Scaffolded by `scripts/new-run.sh` at run start. If the project has no `docs/` and no obvious equivalent, ask before writing. Reports are for the team; keep private evidence out of public repos (the evidence folder is git-ignored by the scaffold).

## 2. Severity

Severity is user/business impact, judged in the domain's words — not CVSS:

| Severity | Meaning |
|---|---|
| **Blocker** | A critical journey is impossible, money/data is wrong at scale, access is wrongly granted to private data, or the build does not stand up. The gate fails. |
| **High** | A key journey fails for a persona, a refusal leaks side effects, or a primary UI control is unusable at a default viewport. |
| **Medium** | A secondary journey fails, a rule/limit is wrong in an edge case, or a real UI defect (overflow, overlap, off-scale spacing repeated) impedes use. |
| **Low** | Cosmetic-but-real defect, minor copy/consistency issue, narrow edge case with a workaround. |
| **Info** | Observation worth knowing; no user impact demonstrated in this run. |

UI severity mapping lives in `references/ui-review.md` §5. When unsure between two levels, pick the higher and say why in one clause ("High: checkout unreachable at 360px for paid persona").

## 3. Triage (before anything becomes a finding)

Every FAIL is triaged by the orchestrator before entering the ledger:

1. **Reproduced?** Executor already re-ran suspected flakes once. Orchestrator may require one more reproduction for Blocker/High.
2. **Product defect** → finding (`QA-F-###`).
3. **Environment/rig problem** (identity expired, fixture missing, device dropped, hand-off timeout) → case `NOT RUN (environment)`/`BLOCKED`; recorded in Limitations, never as a finding. Fix the rig or carry the gap explicitly.
4. **Wrong expectation** (case expected behaviour the product correctly differs from — rule revised, docs ambiguous resolved by user) → verdict recorded, finding marked `Not a defect` with who decided and why. The ledger row keeps history; future runs plan from the corrected rule.
5. **Cascade** → several FAILs, one root cause: keep one row per case (IDs are cheap) but group them in the report under one root-cause heading, and mark duplicates `Duplicate of QA-F-###` in the ledger. Developers fix causes, not symptoms.
6. **Flaky** → passes on retry but failed once: report as Low/Info finding with the failure evidence attached unless it passes 3/3 clean reruns, in which case note it in Limitations.

Root-cause notes cite `file:line` when source was read; otherwise describe the component/endpoint/page precisely enough to find it.

## 4. IDs

- `QA-F-001`… — findings. Project-wide, never reused, never renumbered. `scripts/new-run.sh` prints the next free number by scanning the ledger, prior reports, and a legacy `docs/qa/findings-qa.md` when present. Continue an existing series; never restart at 001 over old findings.
- `QA-<AREA>-<nnn>` — test cases (in the case file).
- Report — `report-<type>-YYYYMMDD`, `-02` suffix for a second same-type same-day run.

## 5. What a finding must contain

The bar: a developer reproduces it in under ten minutes and fixes it without asking a question.

- ID, case ID(s), severity, status, title in ubiquitous-language terms.
- Persona + surface (API/page/screen, viewport/device for UI) + environment + tested commit.
- Expected vs actual — the rule/contract/threshold and the observed value (status/code, counter, rect, contrast ratio, screenshot).
- Steps to reproduce — numbered, copy-pasteable; secrets as placeholders (`$TOKEN`, `$(cat "$SECRETS/qa_pro_a")`); UI steps name page, control, viewport.
- Evidence — paths under `evidence/<run>/<case>/` (request/response, audit JSON, screenshots), redacted.
- Likely root cause — component/endpoint/`file:line` when known; honest "unknown, suspected X" otherwise.
- Fix verification — the exact case/steps that will prove it fixed in a sanity/retest run.

This skill reports; it does not fix product code. Suggested fix direction is welcome in one line ("the preview cookie isn't applied to the home route") — diffs belong to development work.

## 6. Report shape

Follow `templates/report.md`:

1. Header (type, tested commit, environment, front-ends, models, previous report, status Draft/Final).
2. Gate verdict + one-paragraph summary (counts, headline failures).
3. Results by area (case table with final statuses).
4. Findings (summary table + per-finding blocks; cascades grouped).
5. UI findings summary (merged into §4 findings, but with their own roll-up table: page × viewport × worst issue, plus baseline deltas).
6. Spend (target-side by category; agent batches when known).
7. Limitations & not-tested (missing tools/models/vision/devices, unprovisioned personas, NOT RUN reasons).
8. Cleanup & end state (deleted, restored-to-baseline proof, explicit leftovers).
9. Delta section for sanity/regression (fixed-verified / still-present / new / carried — see `references/retest.md`).
10. Recommended next step (fix list order → sanity verify → regression).

## 7. Ledger updates

Append new findings as `Open`; set `Last verified` on reproduced ones; move verified fixes to `Verified fixed`; reopen still-present fixes as `Reopened`; record `Accepted` (user decision + why), `Not a defect`, and `Duplicate of …` explicitly. Keep table rows parseable — `new-run.sh` scans for `QA-F-` IDs. A user marks `Fixed (pending verification)` by editing the ledger or telling the agent which IDs were fixed.

Status flow:

```
Open ──► Fixed (pending verification) ──► Verified fixed
                  │
                  └──► Reopened ──► Fixed (pending verification) …
Open ──► Accepted        (user decision; record who/why)
Open ──► Not a defect    (expectation was wrong; record the corrected rule)
Open ──► Duplicate of QA-F-###   (same root cause)
```

## 8. Statistics

Counts by final status (PASS/FAIL/BLOCKED/NOT RUN variants), by severity, by persona, and by surface (API/web UI/mobile UI). Tables, not charts. Sanity/regression reports add the delta table (fixed / still present / new / carried forward).

## 9. Hygiene

- Run `scripts/redact.sh docs/qa-reports` (and `--check` to verify clean). If `gitleaks` is installed, `gitleaks dir docs/qa-reports -v --redact` must come back clean.
- Identity **names** only — never passwords, tokens, cookies, OTPs, reset links, or session values, not even of test accounts. A value that must appear is masked (first 4 chars + length).
- Screenshots: check none shows a secret, a real person's data, or a production host; retake or exclude with a note.
- Read the report once as the developer who will fix it. Anything unclear is a defect in the report.

## 10. Hand-off

Tell the user, in this order: the gate verdict, blockers and highs with case IDs, counts (pass/fail/not-run), what was not tested and why, and the single recommended next command (usually `/sanity-test verify QA-F-…` after fixes, or `/regression-test` for release). Then set `state.md` Done: `Next` = the offered follow-up or the user's choice. The next invocation summarizes a Done run; it never silently restarts one.
