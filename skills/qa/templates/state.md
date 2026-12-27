# QA state — {{TARGET}} — {{DATE_YYYYMMDD}}

> The single "where did we leave off" file for the active run. The `qa` skill updates it at every stage boundary, after each execution batch, and whenever it stops to wait for the user (`references/start-and-resume.md`). Paths and identity names only — never passwords, tokens, cookies, or OTPs.

| | |
|---|---|
| Run date | {{DATE_ISO}} |
| Type | {{TYPE}} |
| Focus | *(sanity: area/change/finding IDs · regression: baseline · smoke: —)* |
| Previous report | *(filename, or "None")* |
| Test cases | `test-cases-{{TYPE}}-{{DATE_YYYYMMDD}}.md` |
| Report | `report-{{TYPE}}-{{DATE_YYYYMMDD}}.md` |
| Stage | 1 |
| Status | In progress |
| Profile | Local (dedicated) · Staging — production is refused |
| Target source | *(path or Git URL)* |
| Tested commit | *(commit SHA / tag / build id)* |
| Base URL(s) | *(masked hosts; API + web front-end)* |
| Front-ends | *(none · web · android · ios · cross-platform — driver + device)* |
| Test identities | *(identity names only, e.g. `qa_free_a`, `qa_pro_a`, `qa_admin_a`)* |
| Secrets directory | *(absolute path, or "not created" / "gone — re-login needed")* |
| Local stack | *(where it runs, or "n/a — staging")* |
| Database | *(masked host/db name; dedicated test DB only)* |
| Planner model | *(provider/model — confirmed at stage 3)* |
| Executor model | *(provider/model — confirmed at stage 3)* |
| Vision probe | *(n/a · PASS · FAIL — executor + date)* |
| Spend caps | *(per-category + total caps, or "no paid target calls")* |
| Evidence | `evidence/{{TYPE}}-{{DATE_YYYYMMDD}}/` |
| Spend ledger | *(path under run dir, or "n/a")* |
| Next | Stage 1: confirm source location and build the Product Model |
| Waiting on | — |
| Updated | {{DATE_ISO}} |

Stage numbers follow `SKILL.md`: 1 Understand · 2 Scope & environment · 3 Tools & models · 4 Plan · 5 Execute · 6 Report · Done. Sanity/regression delta classification happens inside stage 4 (`references/retest.md`). Status: In progress · Waiting on the user · Blocked · Done.

## Progress log

- {{DATE_ISO}} — Run created ({{TYPE}}).
