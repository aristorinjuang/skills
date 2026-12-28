# Code review findings ledger — {{TARGET}}

> The single source of truth across reviews. Every finding gets a `CR-###` ID here and keeps it forever. Reports link to these IDs, and every review reads this file first: findings on unchanged code are carried forward by ID, fixes on changed code are verified, and code outside the new scope is left alone.

## Findings

| ID | Title | Pass | Severity | Fingerprint | Introduced in | First seen | Last verified | Status | Fixed in | Reports |
|---|---|---|---|---|---|---|---|---|---|---|
| CR-001 | | domain · bugs · security | | `path#rule#hash` | `<sha>` · WORKTREE | YYYY-MM-DD | YYYY-MM-DD | Open | — | [review](review-YYYYMMDD-HHMM.md) |

## Status values

| Status | Meaning |
|---|---|
| Open | Present at the last review that covered its code |
| Fixed (pending verification) | The user says it is fixed; the next review covering that code verifies it |
| Verified fixed | The reviewer read the fix and the finding no longer applies |
| Reopened | Marked fixed, but still present |
| Accepted risk | The user decided to live with it — record who and why |
| Suppressed | False positive — record why |

## How to mark something fixed

Change its **Status** to `Fixed (pending verification)`, or simply tell the agent which IDs you fixed. The next `/go-code-review` that covers that code sets `Verified fixed` (with the fixing commit) or `Reopened`.

## ID allocation

IDs are never reused and never renumbered. Keep IDs at the start of each row so `scripts/new-review.sh` can scan them.
