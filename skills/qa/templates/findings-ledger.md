# Findings ledger — {{TARGET}}

> The single source of truth across runs. Every finding gets a `QA-F-###` ID here and keeps it forever. Case files link to these IDs; every sanity/regression run reads this file first. When a run starts, `scripts/new-run.sh` prints the next free ID (it also scans prior reports and a legacy `docs/qa/findings-qa.md` if present — numbering continues, never restarts).

## Findings

| ID | Title | Case | Severity | First seen | Last verified | Status | Fixed in | Reports |
|---|---|---|---|---|---|---|---|---|
| QA-F-xxx | | QA-…-nnn | | YYYY-MM-DD | YYYY-MM-DD | Open | — | [report](report-<type>-YYYYMMDD.md) |

## Status values

| Status | Meaning |
|---|---|
| Open | Reproduced at the last run |
| Fixed (pending verification) | The user says it is fixed; the next sanity/regression verifies it |
| Verified fixed | The fix-verification case no longer reproduces it |
| Reopened | Marked fixed, but still reproducible |
| Accepted | The user decided to live with it — record who and why |
| Not a defect | The expectation was wrong — record the corrected rule |
| Duplicate of QA-F-### | Same root cause as another finding |

## How to mark something fixed

Change **Status** to `Fixed (pending verification)`, or simply tell the agent which IDs you fixed. The next sanity (`verify`) or regression run checks each one and sets `Verified fixed` or `Reopened`.

## ID allocation

IDs are never reused and never renumbered. Keep IDs at the start of each row so `scripts/new-run.sh` can scan them.
