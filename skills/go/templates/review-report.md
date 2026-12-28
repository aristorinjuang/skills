# Code review — {{TARGET}} — {{STAMP}}

| | |
|---|---|
| Report ID | CR-R-{{STAMP}} |
| Date | {{DATE_ISO}} |
| Status | Draft · Complete · Drifted *(the working tree changed during the review — re-run)* |
| Scope mode | uncommitted · unpushed · unmerged · branch · explicit ref · explicit range |
| Base → head | `<sha>` → `<sha>` · `WORKTREE` |
| Diff hash / tree hash | `<sha256>` / `<sha256>` |
| Reviewer | *(model reference, e.g. provider/model)* |
| Gates | full · static · offline — *(commands in §6)* |
| Previous reviews | *(links, or "None")* |

> No credential values belong in this report: a credential is named by `file:line` only. Run `scripts/redact.sh --check docs/code-reviews` before hand-off.

## 1. Verdict

| Severity | New | Carried forward | Fixed (pending) | Verified fixed | Reopened | Total open |
|---|---|---|---|---|---|---|
| Critical | | | | | | |
| High | | | | | | |
| Medium | | | | | | |
| Low | | | | | | |
| Info | | | | | | |

**One sentence.** *(What the changes do, and whether anything blocks a push or merge — "no blockers found by this review", never "secure".)*

**Fix first**

1.

## 2. Scope

**Commits in range** *(SHAs and dates only — commit messages are not reviewed)*

| SHA | Date | Findings |
|---|---|---|
| | | |

**Diffstat** — N files (+A/−D), of which N Go files; N untracked. *(Mode `uncommitted`: say how many later commits are outside this review.)*

**Not read**

| Why | Files |
|---|---|
| Credential-looking — skipped by name, never opened | |
| Generated or vendored — covered by the gates only | |
| Binary or empty | |

**Supply-chain and build changes** *(from `go.mod`, Makefile, CI, Dockerfile)*

- New modules:
- `go` / `toolchain` directive changes:
- Build config changed:

## 3. Findings

| ID | Title | Pass | Category | Severity | Confidence | Status | Location | Introduced in |
|---|---|---|---|---|---|---|---|---|
| {{NEXT_CR_ID}} | | domain · bugs · security | | | Confirmed by reading · Likely · Needs verification | New | `path:line` | `<sha>` · WORKTREE |

*(Sorted by severity, then by file. A carried-forward finding keeps its ID and links to the report that explained it.)*

## 4. Detailed findings

*(One block per new or reopened finding, highest severity first — copy the block below. Carried-forward findings get a row in §3 only.)*

### CR-###: *(title — what is wrong, where, with what impact)*

| | |
|---|---|
| Severity | Critical · High · Medium · Low · Info |
| Confidence | Confirmed by reading · Likely · Needs verification |
| Pass | domain · bugs · security |
| Category | *(e.g. A01:2025 Broken Access Control · CWE-639; `aggregate boundary`; `error handling`)* |
| Status | New · Reopened |
| Location | *(path/file.go:line)* |
| Introduced in | *(`<sha>`, or WORKTREE for uncommitted changes)* |
| Fingerprint | `path#rule#hash` |

**What is wrong.**

**Why it matters.**

**Evidence.** *(at most ten lines, fenced; a credential-like value is never quoted)*

```go
```

**Suggested fix.** *(prose, or a fenced diff labelled "suggestion — not applied")*

**Suggested test.** *(every security finding and anything below "Confirmed by reading": test name, arrange, act, assert — the input that demonstrates the problem and the safe expectation)*

## 5. Questions for you

*(What the reviewer cannot decide: intended behaviour, or domain model drift — the code now says one thing, `docs/` another. Unknowns are questions, not findings.)*

1.

## 6. Gates & execution log

| Gate | Command | Result | Introduced by this change |
|---|---|---|---|
| gofmt | `gofmt -l <changed .go files>` | clean · N files | — |
| go vet | `GOTOOLCHAIN=local GOFLAGS=-mod=readonly go vet ./...` | pass · fail | |
| lint | *(the project's target, or the pinned `go run` command)* | pass · fail | yes · no · pre-existing |
| stylecheck | `cd scripts/stylecheck && go run ./cmd/stylecheck <project-root>` | pass · fail | |
| tests | `GOTOOLCHAIN=local GOFLAGS=-mod=readonly go test ./...` | pass · fail · not run (static) | |
| race | *(only when concurrency was touched)* | pass · fail · not run | |
| modernize | `go fix -diff ./...` | clean · N suggestions | |
| modules | `go mod tidy -diff` *(when `go.mod` changed)* | clean · dirty | |
| vulnerabilities | `govulncheck ./...` | clean · N (introduced · pre-existing) | |
| secret scan | *(only a scanner the project already runs, redacted output)* | clean · N · not run | |

- Environment overrides: `GOTOOLCHAIN=local`, `GOFLAGS=-mod=readonly`*(, `GOPROXY=off` in offline mode)* — nothing was written with `go env -w`.
- Modules downloaded: *(list, or "none")*
- Tools & versions:
- Working tree before → after: `tree_hash` *(identical = the review changed nothing; otherwise §7 says what moved)*

## 7. Not reviewed

| Area | Why |
|---|---|
| | *(excluded files, gates that could not run, the one-level collaborator depth, the reviewer model, anything else)* |

## 8. Suggested next steps

1. Fix in severity order. This report is the input for a new session on the `go` skill's **code** entry point — test-first for every behaviour change.
2. Mark fixed IDs `Fixed (pending verification)` in `findings-ledger.md`, then re-run `/go-code-review`.
3. *(When the change adds endpoints or touches authentication, payments, or tenant boundaries:)* `/pentest` on a local or staging environment before merge.

## Appendix — Changelog

| Date | Change |
|---|---|
| {{DATE_ISO}} | Report created |
