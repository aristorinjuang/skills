# Scope, environment & identities

Load this reference for the **Scope & environment** stage. Order matters: close the scope gate, then prove the environment is a testing environment, then prepare identities and the safety net. Prerequisites are settled here — before planning (stage 4) and testing (stage 5).

---

## 1. The scope gate (no traffic before this)

Record in the test-cases header (`templates/test-cases.md` §1) before sending a single request:

- **Authorization** — the user owns the target or is authorized to test it.
- **Test type and focus** — smoke / sanity (named focus) / regression (baseline), per `references/test-types.md`.
- **In scope** — source commit, base URLs/hosts, front-ends/pages/screens, personas, features.
- **Out of scope** — production and anything touching it (shared SSO, live payments, real mail/SMS providers, other tenants' real data), load/stress testing, security exploitation.
- **Forbidden actions** — destructive writes beyond seeded test data, disabling controls, mailing real people, spending beyond caps.
- **Test window and pace** — when testing may run; a request-rate ceiling on shared staging.
- **Stop conditions and contact** — what halts the run and who is told.
- **Data handling** — evidence location, redaction, who may read reports.

If the user cannot authorize the test, stop here.

### Production is refused — always

If the user gives production URLs or credentials:

1. Do not use them.
2. Say so plainly; ask for the testing equivalents.
3. If none exist, propose a local dedicated stack.

Signals that an environment is production — any one means stop and ask:

- The user says so, or the URL is the bare public domain with no `staging`/`test`/`qa`/`dev`/`.test`/`.internal`/`localhost` marker.
- `APP_ENV`/`ENV`/`NODE_ENV` is `production`/`prod`/`live` in the target's config.
- Credentials belong to real customers/employees; responses contain real people's data.
- Live payment keys (`sk_live_…`, sandbox flags off), real provider keys with no spend cap agreed.
- Edge protections suggesting live traffic (WAF, production rate limits, production hostnames).

`scripts/env-guard.sh` mechanizes the config-side signals and prints masked hosts plus the env file it judged. Run it before planning: any FAIL blocks traffic. On staging run it with `--strict` — every remaining WARN needs the user's explicit acknowledgement, recorded in `state.md`/test-cases header; exit 0 alone is not a safety verdict. If the guard refuses because several env files exist, the user names the file with `--env-file` and the test stack must be launched with that same file. When in doubt, assume production and ask.

## 2. Profiles

| | Local (dedicated) | Staging |
|---|---|---|
| API/functional | Mandatory | Mandatory |
| Web UI | Tested when a web front-end is served | Tested when reachable |
| Mobile UI | Emulator/simulator/device the user provides | Same; builds must be test builds |
| Infrastructure | The agent may launch its **own** stack; local infra is an oracle for verification | Read/observe only as agreed; never the agent's to change |
| Database | **Dedicated test DB required** (below) | The staging DB itself; agent never writes SQL |
| Destructive actions | Only reversible actions on seeded test data | Only reversible actions on test identities' data |
| Stop / restart / restore / migrate | **Never by the agent on shared infra**; launching the dedicated stack is allowed | **Never by the agent** — the user performs them |

## 3. Local profile: dedicated means dedicated

Launching locally is allowed only when **all** of these hold. `env-guard.sh --profile local` checks what it can from config; the user confirms the rest in one line.

- **Dedicated test database.** A database created for testing: name marked `test`/`qa`/`scratch` (or a `TEST_DATABASE_URL`), on a scratch cluster/port, or a copied/dedicated SQLite file path. The development database, the production database, and any database other people use daily do **not** qualify — even on localhost. If only a shared dev DB exists, stop and ask the user to create/provide a dedicated one (or approve the exact commands to create it).
- **Separate data namespace.** Distinct data dir, upload/storage bucket prefix, Redis DB/index or key prefix, and non-conflicting ports — so test artefacts never land in shared state.
- **Safe outbounds.** E-mail to a local catcher (Mailpit or the app's stdout/dev fallback); webhooks/callbacks to a catcher or disabled; payments **only** against a sandbox/simulated provider with fake funds and non-settling execution (test-mode keys/cards) — never a live provider, a real card, or a settling charge, and a case that needs real money movement is out of scope: stop for the user. LLM/provider keys either sandboxed, mocked, or covered by an agreed spend cap (token spend only — a "cap" never authorizes real product charges).
- **Reversible start.** Migrations/seeds for the dedicated DB only. A pre-run snapshot/dump path is recorded; taking it is fine, **restoring is the user's action**.
- **Recorded.** Profile, ports, DB mask (host/db name only), stack location, and dump path go into `state.md`.

If any item cannot be met, the local profile is not ready: ask the user to supply the missing piece or switch to staging. Never silently reuse a shared database "because it is local".

## 4. Staging profile

Ask the user for:

- Base URLs per service/API version, web front-end URL(s), and mobile build/device route.
- **Test identities per persona** (§6) — provisioned by the user or self-registrable with test mailboxes. Never personal employee/customer accounts.
- Which third parties are sandboxed (payments, e-mail, SMS, LLM) — payments sandboxed/test-mode with fake funds and non-settling execution is a profile requirement, not an option — and the token-spend caps for anything not sandboxed.
- Who performs operational changes (restarts, restores, seeding) — always the user; the agent requests, waits, and records.
- Test window, other users of the environment, rate ceiling, and whom to call if something breaks.
- Log/metric access if the plan should assert on side effects (audit lines, job states).

## 5. Safety net (both profiles)

Before the first executing batch:

- Baseline health/next step recorded (health endpoint 200, app boots, sign-in works for one identity).
- Seeded peer/victim data per persona where cross-user cases need it — created through the API/UI or by the user's approved setup, never by executor SQL writes.
- Fixtures named in cases exist (uploads, audio/image files, payment fixtures, mobile test builds/devices).
- Cleanup path per writable case is known (delete via API/UI as the owning persona).
- Spend caps recorded (`state.md` — LLM/provider token spend only; payments run sandboxed with fake funds and never settle) with a ledger file ready under the run directory.

## 6. Test identities

- One identity per persona minimum; **two per persona** (actor + peer) wherever a case touches another user's data, invitations, sharing, or isolation.
- Identity **names only** enter the conversation, cases, and reports: `qa_free_a`, `qa_pro_b`, `qa_admin_a`…
- Secrets live in a secrets directory outside the repo: `${XDG_RUNTIME_DIR:-/tmp}/qa/<project>/`, created under `umask 077` (directories `0700`, files `0600`), one file per identity (password/token/cookie jar/storage state). Cookie jars and storage-state files are secrets — they never enter evidence (`redact.sh` cannot reliably mask jar formats). On staging, the user drops a credentials file locally (owner-only); the agent copies it into the secrets dir **file-to-file inside a single shell command** (`cp`/`install`) — values are never read into a tool call, printed, echoed, or returned as command output, and the agent never `cat`s it to inspect contents (paths and identity names only, always). After the report is Final, delete the secrets dir and record the deletion.
- Personas are the Product Model's ladder (anonymous has no identity). If a persona cannot be provisioned, its cases become `NOT RUN (environment)` — recorded, not silently dropped.
- Locally, identities are created through the app's own flows (registration, catcher-read OTPs/links) or a user-run seed. Tokens move from responses into files inside shell commands (response redirected to a file in the same command, e.g. `curl -o`, `jq` redirect) — never read back into a tool call, never echoed, never pasted into chat or reports.

## 7. Front-end access prerequisites

Settle these now, not mid-execution:

- **Web:** base URL(s) reachable from the test machine; how hostnames resolve — prefer real DNS or browser `--host-resolver-rules`; editing `/etc/hosts` is a system change the **user** performs, never the agent; which browsers are acceptable; login route per persona.
- **Mobile:** platform(s); driver the user already uses (Maestro, Appium, adb/`uiautomator`, XCUITest/`simctl`, Detox…) and its entry command; emulator/simulator preferred over a physical device (on a physical device the user connects it, testing touches only the test app, and notifications are suppressed before screenshots); test build variant; screenshot route. If no driver exists, record mobile UI as screenshot-review-only (user supplies screenshots) or `NOT RUN (environment)` — never install a mobile stack without consent.
- **Locales/themes:** which languages and light/dark variants exist and how to reach them, if UI cases should cover them.

## 8. Record and hand off

Write profile, base URLs, front-ends, identity names, secrets-dir path, sandbox/cap status, and operational owner into `state.md` (stage 2 cells) and the test-cases header. Anything unresolved becomes a `Waiting on` question — planning does not start around missing prerequisites.
