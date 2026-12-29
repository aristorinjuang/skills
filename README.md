# Aristo Rinjuang — Agent Skills

[![skills.sh](https://skills.sh/b/aristorinjuang/skills)](https://skills.sh/aristorinjuang/skills)

My [Agent Skills](https://agentskills.io/) in one collection repo: **DDD** end-to-end, **Go** in house style (with a read-only `/go-code-review`), **pentest** (OWASP Top 10), **QA** (smoke / sanity / regression), and **web** front-end (foundation-first `base.css` + `app.css`, stack decisions, UI tests). They are designed to compose — the DDD skill's artifacts feed the Go, pentest, web, and QA skills — so they live together and link to each other here.

## The skills

| Skill | What it does | Entry points |
|---|---|---|
| [`ddd`](skills/ddd/SKILL.md) | Domain-Driven Design end-to-end: decides whether a project warrants DDD at all, then models and implements it; can also recover the as-is domain model from an existing codebase (`extract`) | lifecycle by default; `/ddd extract` (or `/ddd-extract` in OpenCode) on explicit request |
| [`go`](skills/go/SKILL.md) | Install/switch Go versions and write, test, benchmark, and modernize Go in house style (file-layout contract, embedding OOP, sentinel errors, table-driven Testify tests, version-gated modern Go); review a change read-only before it is pushed | install / tools / new project / code (default) / tests / modernize / review (`/go-code-review` in OpenCode) |
| [`pentest`](skills/pentest/SKILL.md) | OWASP Top 10 (2025) penetration test of an API end-to-end — business first, user-tier ladder, tracked report with hardening reminders; never production | `/pentest` in OpenCode, or "run the pentest" |
| [`qa`](skills/qa/SKILL.md) | Smoke, sanity, and regression QA end-to-end on a testing environment: prerequisites and models first, planner/executor subagents, API + UI checks as named personas; never production | `/smoke-test`, `/sanity-test`, `/regression-test` in OpenCode, or plain words |
| [`web`](skills/web/SKILL.md) | Website/web-app front-end end-to-end: foundation first (`base.css` reset + typography, then `app.css`), font/icon/image budgets, Tailwind-vs-CSS and framework decisions, Figma slicing (`/web-slicing`), then measurable + vision UI tests and a Lighthouse gate until clean | new project / style / build (default) / slicing (`/web-slicing`) / ui-test (`/web-ui-test`) / pagespeed (`/web-improve-pagespeed`) in OpenCode |

## How they fit together

- **`ddd` produces the domain model** (`docs/domain-context.md`, `docs/ubiquitous-language.md`, `docs/bounded-context-*.md`, class diagrams, context map) that the other skills read: `pentest` turns ownership rules and invariants into attack cases (IDOR first among them), and `qa` turns journeys and state machines into test cases.
- **`go` implements and reviews** — its tactical DDD (aggregates, value objects, repositories in Go) hands all strategic modeling back to the [`ddd`](skills/ddd/SKILL.md) skill, and `/go-code-review` checks a change against that model, the house style, and the OWASP Top 10 before it is pushed — by reading, never by contacting a running system.
- **`qa` tests functionally; `pentest` attacks.** Authorization checks are QA's functional job; deep exploitation is the [`pentest`](skills/pentest/SKILL.md) skill's. The two keep separate ledgers (`QA-F-###` vs `PT-`/`REC-`) under `docs/qa-reports/` and `docs/pentest-reports/`. Code review keeps its own (`CR-###` under `docs/code-reviews/`).
- **`web` builds the front-end; `qa` gates it.** The web skill slices designs and builds UI to the house foundation, then runs its builder UI-test loop (measurable audit + vision review, fix until clean). Formal, recorded UI regression — baselines, persona runs, release gates — hands off to [`qa`](skills/qa/SKILL.md). DDD journeys/personas feed both: web builds the screens, qa verifies them as personas.
- A typical chain: `ddd` (model) → `go` (implement test-first) → `web` (build the UI) → `go` (review before push) → `qa` (verify as personas) → `pentest` (attack as personas).

## Install

Pick **one** route per agent — installing the same skill twice (e.g. plugin + skills.sh) leaves duplicates.

### skills.sh — any agent (editable copies)

```bash
npx skills add aristorinjuang/skills            # choose skills interactively
npx skills add aristorinjuang/skills --all      # everything, no prompts
npx skills add aristorinjuang/skills --skill ddd --skill go   # just these two
```

Works with any Agent Skills-compatible agent (Claude Code, Cursor, Codex, Copilot, Windsurf, Gemini, OpenCode, Cline, Amp, Goose, and others). To update, re-run `add`; `npx skills update` does not pick up skills added upstream since the install.

### Claude Code — plugin marketplace (self-updating)

```bash
claude plugin marketplace add aristorinjuang/skills
claude plugin install aristorinjuang-skills@aristorinjuang
```

Also usable as a plugin marketplace by Codex and Copilot (`.claude-plugin/marketplace.json`); the `skills` CLI reads `.claude-plugin/plugin.json` too.

### OpenCode commands: `/ddd-extract`, `/go-code-review`, `/pentest`, `/smoke-test`, `/sanity-test`, `/regression-test`, `/web-ui-test`, `/web-slicing`, `/web-improve-pagespeed`

The `ddd`, `go`, `pentest`, `qa`, and `web` skills bundle OpenCode command files, but `npx skills add` installs only skill folders — and OpenCode discovers commands solely in `~/.config/opencode/commands/` (global) and `<project>/.opencode/commands/` (project), never inside a skill folder. So after installing, register the commands one of two ways:

**1. The installer script** — from a checkout of this repo; it finds the skills next to itself, in the project's `.agents/skills/`, or globally under `~/.agents/skills/`:

```bash
scripts/install-commands.sh                       # global: ~/.config/opencode/commands/
scripts/install-commands.sh --project             # this project: .opencode/commands/
scripts/install-commands.sh --project=/path/to/project
scripts/install-commands.sh --list                # preview the copies, change nothing
```

It never clobbers a differing command file without `--force` (identical files are left unchanged; see `--help`), and a partial install (e.g. only the `qa` skill) installs what is present and lists the rest as skipped.

**2. By hand** — for a project install (`npx skills add …` run in the project writes `<project>/.agents/skills/`):

```bash
mkdir -p <project>/.opencode/commands
cp <project>/.agents/skills/ddd/commands/ddd-extract.md <project>/.opencode/commands/
cp <project>/.agents/skills/go/commands/go-code-review.md <project>/.opencode/commands/
cp <project>/.agents/skills/pentest/commands/pentest.md <project>/.opencode/commands/
cp <project>/.agents/skills/qa/commands/{smoke-test,sanity-test,regression-test}.md <project>/.opencode/commands/
cp <project>/.agents/skills/web/commands/web-ui-test.md <project>/.opencode/commands/
cp <project>/.agents/skills/web/commands/web-slicing.md <project>/.opencode/commands/
cp <project>/.agents/skills/web/commands/web-improve-pagespeed.md <project>/.opencode/commands/
```

For a global install (`npx skills add -g …`), use `~/.agents/skills/…` as the source and `~/.config/opencode/commands/` as the target instead. The command files are copies — re-register them after updating the skills. And if you start by plain words ("run a smoke test", "review my changes", "check responsiveness", "slice this design", "check pagespeed"), the `ddd`/`go`/`qa`/`pentest`/`web` skills themselves offer to copy their command files in (one-line consent, project scope) before continuing. On agents without OpenCode commands, plain words do the same thing.

## Repository structure

```
.claude-plugin/     marketplace.json + plugin.json (the 5 skills)
scripts/
  install-commands.sh   copy the OpenCode command files (above)
skills/
  ddd/                  SKILL.md · commands/ · references/ · templates/
  go/                   SKILL.md · commands/ · references/ · templates/ · scripts/ · assets/
  pentest/              SKILL.md · commands/ · references/ · scripts/ · templates/ · assets/
  qa/                   SKILL.md · commands/ · references/ · scripts/ · templates/ · assets/
  web/                  SKILL.md · commands/ · references/ · templates/ · scripts/ · assets/
```

---

## `ddd` — Domain-Driven Design, end-to-end

[`ddd`](skills/ddd/SKILL.md) implements DDD end-to-end — and, just as importantly, decides **whether a project warrants DDD at all** before writing a single aggregate. It follows Vernon's *Implementing Domain-Driven Design* as collaborative modeling: it asks probing questions, proposes a model, and iterates with you rather than dumping artifacts.

**Default lifecycle** — designing a new system or modeling a domain; running Event Storming and carving bounded contexts; deriving microservice boundaries from a context map; designing aggregates, entities, value objects, domain events, repositories; refactoring an existing (anemic) codebase toward DDD; auditing code against a domain model.

**`extract` entry point** (`/ddd extract`; `/ddd-extract` in OpenCode) — you inherited a legacy project and must understand it before building; you're a new hire on an unfamiliar system; you want to know whether an existing project is DDD-compatible, and what its contexts are if so. Extraction is **user-directed only** (scanning is expensive): the skill recovers the **as-is** model from code — language detected first, per-language lens loaded — and the default lifecycle then forges the **to-be** model on top of it. Code is a hypothesis source, not ground truth; divergences between code, docs, and practice are recorded as hotspots, never smoothed over.

The default lifecycle is staged so the worthiness gate is never skipped:

1. **Assess** — greenfield vs brownfield, detect stack and anemic/rich model.
2. **Gate** — classify the subdomain (Core / Supporting / Generic) and recommend **Full DDD**, **Light DDD**, or **plain CRUD** (it will tell you plainly when DDD is overkill).
3. **Discover** (strategic) — Event Storming, ubiquitous language, context map, optional service topology.
4. **Model** (tactical) — aggregates, entities, value objects, domain events, repositories; one implementation-ready class diagram per bounded context.
5. **Implement** — idiomatic DDD code adapted to the detected stack.
6. **Audit** (optional) — score existing code against a domain model.

```
skills/ddd/
  SKILL.md                      workflow + frontmatter (name, description); two entry points
  commands/
    ddd-extract.md              the OpenCode /ddd-extract command (extract entry point)
  references/
    assess.md                   detection, the DDD-worthiness gate, audit scorecard
    strategic-design.md         subdomains, bounded contexts, context mapping, event storming
    tactical-patterns.md        aggregates, entities, value objects, events, repositories, factories
    implement.md                detect & adapt codegen
    stacks/                     per-language implementation guidance (TS, Py, Go, Rust, Java, C#, PHP, C++)
    extract/                    extract entry point: methodology, language detection, lenses
      extract.md                language-neutral methodology: phases, evidence discipline, gate, validation
      language-detection.md     backend-language detection; polyglot handling
      _generic.md               fallback lens (no idiom hints needed)
      _template.md              lens shape + acceptance checklist
      go · typescript · java · python · csharp · rust · php · cpp .md
  templates/
    domain-context.md  ubiquitous-language.md  context-map.puml  service-topology.puml
    bounded-context.md  class-diagram.puml     sequence-diagram.puml
    extraction-notes.md  conventions.md
    extract/                    as-is variants used by the extract entry point
      domain-context.md  ubiquitous-language.md  context-map.puml
      bounded-context.md  class-diagram.puml (as-coded)
```

### Extraction lens validation status

| Lens | Status |
|---|---|
| `_generic.md` | Complete fallback lens (all 14 concepts, heuristic by design — no idiom hints to validate) |
| `go.md` | **Best-effort — unvalidated against a real legacy project yet.** First real-world run is the acceptance test; refine from what it misses. |
| `typescript.md`, `java.md`, `python.md`, `csharp.md`, `rust.md`, `php.md`, `cpp.md` | Best-effort — written to the `_template.md` acceptance checklist; not yet smoke-tested against real codebases. Treat their hints as starting points, verify against the repo in front of you. |

## `go` — Go/Golang: install, code, test, benchmark, modernize

[`go`](skills/go/SKILL.md) makes an AI agent write Go like a careful human maintainer — in Aristo Rinjuang's house style — and set up the machine to match: many Go versions side by side in `~/sdk`, switched by one symlink, with pinned tools and tests that actually run.

What makes it different:

- **It is a style, not just a language.** File layout is a contract: const → var → private helpers → each struct with its methods (private, then exported) → constructor last. The bundled `stylecheck` enforces it mechanically.
- **OOP the Go way.** Unexported fields, validating `NewX` constructors, embedding instead of inheritance, consumer-side interfaces with compile-time witnesses — the four pillars without Java transplants.
- **Right-sized objects (SOLID in Go).** A file for an object, short files, oversized objects split along responsibility lines — and duplicated production code fails the lint. Includes runnable worked examples (`assets/examples/solid-shapes/`, `assets/examples/concurrency/`, `assets/examples/bdd/`).
- **Concurrency that terminates.** Bounded fan-out, cancellable pipelines, race-free shared state — verified with `-race`, `testing/synctest`, and leak assertions.
- **Tests that mean something.** Table-driven, `<pkg>_test` packages, sentinel `wantErr error` with `assert.ErrorIs`, mockery-generated mocks, `require` then `assert` — plus a checklist of the exact syntax and semantics traps that make AI-written tests fail to compile or lie.
- **Modern Go, version-gated.** `range n`, `slices`/`maps`, `wg.Go`, `b.Loop()`, `new(expr)` — each suggested only when the module's `go` directive supports it, and applied with `go fix` (Go 1.26+) or the pinned standalone modernize command.
- **Locked-down installs — and the agent never changes the machine.** It detects what is installed, previews an install with `--dry-run`, and prints the exact commands for you to run: the checksum-verified download into `~/sdk` (`scripts/install-go.sh`), `go env -w`, the `/usr/local/go` symlink, the `PATH` snippet, pinned `go install …@version`. No `sudo`, no shell-file edits, no credential ever passes through the agent. (See `references/install.md` for the agent/user split.)
- **Review before push, read-only.** `/go-code-review` computes the scope (uncommitted changes first, else commits not yet pushed, else not yet merged), runs the gates in check mode, and has a frontier-model reviewer subagent read the change three ways — domain conformance when a DDD model exists, bugs and test quality, OWASP Top 10 security weaknesses. It writes a findings report and a `CR-###` ledger under `docs/code-reviews/` and changes nothing else: no code, no Git state, no credential value ever read or printed.

When to use: **install / switch** Go versions (`~/sdk` + symlink); **tools** — pin `golangci-lint`, `govulncheck`, `mockery`, `gopls`, `dlv`, `task`, `benchstat`; **new project** (`/go new`) — scaffold `go.mod`, the package grammar, Makefile/Taskfile, lint and mock configs, CI; **code** (default) — write or refactor `.go` files test-first; **tests / benchmarks**; **modernize / audit** — version-gated rewrites, hunting AI-smell tells; **review** (`/go-code-review`) — before you push or merge. The workflow: orient (project contract, `go.mod` version, one exemplar per layer) → Red (failing table test first) → Green + Refactor → verify (`gofmt` → vet/lint/stylecheck → targeted `go test` → race only for concurrency → `go fix` clean → `govulncheck`; never `go build` as proof) → report.

```
skills/go/
  SKILL.md                        entry points + safety rules (name: go)
  commands/
    go-code-review.md             the OpenCode /go-code-review command (review entry point)
  references/
    install.md                    ~/sdk + symlink method, switching, toolchains, private modules
    tooling.md                    pinned tools, go fix vs standalone modernize, Makefile/CI recipes
    style.md                      the file-layout contract, OOP-in-Go rules, naming, errors, process
    ddd-go.md                     tactical DDD in Go (aggregates, VOs, repositories)
    solid-in-go.md                SOLID in Go: responsibility splits, contracts, inversion, DRY
    concurrency.md                goroutines, channels, contexts, bounded fan-out, -race verification
    testing.md                    table tests, sentinel wantErr, mocks, failure checklist
    bdd.md                        Godog acceptance journeys (load only for BDD work)
    benchmarking.md               b.Loop(), benchstat, pprof
    modern-go.md                  version-gated rewrite table
    review.md                     /go-code-review: scope, read-only gates, reviewer, passes, report
    review-security.md            the security pass lens: OWASP Top 10:2025 read in Go
  templates/
    types.go.tmpl  repository.go.tmpl  service.go.tmpl  service_test.go.tmpl
    handler.go.tmpl  handler_test.go.tmpl  benchmark_test.go.tmpl
    Makefile.tmpl  Taskfile.yml.tmpl  .golangci.yml.tmpl  .mockery.yml.tmpl
    ci.yml.tmpl  AGENTS.md.tmpl  agents-pointer.md.tmpl
    review-report.md  review-findings-ledger.md
  scripts/
    latest-go.sh                  daily latest-Go check (once per day per machine)
    check-prereqs.sh              detect-only environment report
    install-go.sh                 verified download into ~/sdk (the user runs it; the agent prints it)
    switch-go-version.sh          verify + print switch commands (changes nothing)
    new-project.sh                scaffold from templates/, then verify
    review-scope.sh               what a review covers — read-only git, SHAs and dates only
    new-review.sh                 scaffold docs/code-reviews/ and print the next CR- id
    redact.sh                     mask credential-like values in review reports
    stylecheck/                   self-contained layout + size checker (stdlib only)
  assets/
    examples/solid-shapes/        runnable SOLID example, one file per object
    examples/concurrency/         bounded fan-out, race-free state, cancellable pipeline
    examples/bdd/                 Godog acceptance journeys over a widget domain
```

Script behaviour is tested on Linux (including failure branches via fake binaries); the macOS branches (`shasum`, `uname` mapping) are untested.

### `/go-code-review` in OpenCode

| Invocation | What happens |
|---|---|
| `/go-code-review` | Review the uncommitted changes; if there are none, the commits not yet pushed; if none, the commits not yet merged |
| `/go-code-review branch` | Everything since the fork point with the upstream (or default branch), uncommitted changes included |
| `/go-code-review origin/main` · `/go-code-review a1b2c3..HEAD` | An explicit base or range |
| `/go-code-review static` · `/go-code-review offline` | Run only the gates that execute nothing · download nothing |
| `/go-code-review model provider/model` | Skip the model question |
| `/go-code-review status` | Ledger summary — open findings by severity — change nothing |
| `/go-code-review focus on the auth middleware` | Free text = instructions for this review |

One question round precedes every run — the reviewer model (shortlisted from your available models, frontier preferred) and the gates (the exact commands, what they would download). Untracked files are reviewed; generated, vendored, binary, and credential-looking files are left out of the reading and listed. For changes you did not author, choose `static offline` and confirm the gate list before anything runs.

Where reviews live:

```
docs/code-reviews/
├── findings-ledger.md       every CR-### finding, with its status
└── review-YYYYMMDD-HHMM.md  one report per review (-02 for a second in the same minute)
```

To mark a finding fixed, change its status in the ledger to `Fixed (pending verification)` — or just tell the agent which IDs you fixed. The next review that covers that code verifies it and sets `Verified fixed` or `Reopened`.

### Security audits on skills.sh

Each skill is listed with routine audits by Gen Agent Trust Hub, Socket, and Snyk, and the `go` skill is written to pass all three: the agent never changes the machine (install commands are printed, not run), a review never reads or prints a credential value, commit messages are never read (the scope records SHAs and dates only), the security lens is prose without payloads, and every OWASP reference is a pointer for the report's reader — nothing is fetched during a review. Before publishing a change to a skill, run Snyk's scanner yourself and iterate until it reports no findings:

```bash
uvx snyk-agent-scan@latest skills/go/SKILL.md   # needs a free SNYK_TOKEN; pass the skill path explicitly
```

Socket and Gen re-run on the registry; check `skills.sh/aristorinjuang/skills/go/security/*` after a push.

Attribution: the install method and the OOP-in-Go pillars come from the author's articles ([Install Go](https://aristorinjuang.com/install-go/), [Object-Oriented Programming in Go](https://aristorinjuang.com/object-oriented-programming-in-go/)); the style and testing rules are generalized from the author's production Go codebase; the tactical DDD shapes adapt the [`ddd` skill](skills/ddd/SKILL.md) in this collection. Tool pins are tested versions from production use unless noted.

## `pentest` — OWASP Top 10 penetration testing, end-to-end

[`pentest`](skills/pentest/SKILL.md) runs an **OWASP Top 10 (2025)** penetration test of an API from first read to tracked report — and refuses to touch production.

What makes it different:

- **Never production.** It tests locally or on staging. Given production URLs or credentials, it refuses them and asks for the testing ones; if there are none, it runs the target locally, infrastructure included.
- **Understands the business first.** It reads the source and the domain docs — including artifacts from the [`ddd`](skills/ddd/SKILL.md) skill — before planning an attack, because flaws like IDOR and business-logic abuse are invisible without the ownership rules.
- **Climbs the user-tier ladder.** It enumerates the user tiers and attacks from the lowest to the highest, as a real user would, trying to reach the tiers above and other users' data.
- **Reminds, not just reports.** Every report carries a hardening checklist and reminders: strong passwords, MFA (an email OTP for email-password logins), and — for LLM/AI apps — don't leak the system prompt and expect prompt injection (OWASP Top 10 for LLM Applications 2026).
- **Tracks across engagements.** Findings and hardening gaps get stable IDs in a ledger. When fixes land or features ship, it retests only what changed.
- **Start or resume with one command.** In OpenCode, `/pentest` starts a new engagement or picks up the paused one exactly where it left off — stage, next action and paths live in `docs/pentest-reports/state.md`. No repeated questions, no repeated attack batches.
- **Credentials never enter the loop.** Test-account passwords, tokens and OTPs stay in a directory outside the repo and are referenced inside commands — never printed into the conversation or the report.
- **Operational changes stay with the user.** It launches its own local stack and takes a read-only dump, but never stops, restarts or restores anything itself — locally or on staging.

When to use: pentest an API or backend locally or on staging; test for IDOR/BOLA, broken access control, privilege escalation, injection, misconfiguration, business-logic flaws; check password, MFA/OTP and session hygiene; test LLM features for prompt injection and system prompt leakage; retest after fixes or a new release.

How it works: **Understand** (source, domain docs, Target Model) → **Scope & environment** (scope gate; production refused) → **Prerequisites** (tools mapped to OWASP categories, installed only with consent) → **Plan** (attack-surface inventory, tier ladder, authorization matrix, go/no-go) → **Attack** (lowest tier first, ten categories, evidence per finding, triage, cleanup) → **Report** (ledger update) → **Retest** (diff since the last tested commit).

| Invocation | What happens |
|---|---|
| `/pentest` | Start a new engagement, or resume the paused one at its recorded next action |
| `/pentest status` | Show where the engagement stands — change nothing |
| `/pentest new` | Force a fresh full engagement (the ledger is kept) |
| `/pentest retest` | Start the delta retest: verify fixes, cover only what changed |
| `/pentest staging profile, focus on A01` | Free text = instructions for this run |

Resuming never redoes finished work and never skips the gates: it re-checks the tested commit, the environment, the scope and the secrets directory, and re-confirms only what changed.

Where reports live:

```
docs/pentest-reports/
├── state.md                    where the active engagement stopped (stage, next action)
├── findings-ledger.md          every finding and hardening gap, with its status
├── plan-YYYYMMDD.md            the plan confirmed before the attack
├── pentest-report-YYYYMMDD.md  the report
└── evidence/YYYYMMDD/          raw captures, redacted (git-ignored)
```

To mark a finding fixed, change its status in the ledger to `Fixed (pending verification)` — or just tell the agent which IDs you fixed.

```
skills/pentest/
  SKILL.md                       workflow + frontmatter (name, description, license)
  commands/
    pentest.md                   the OpenCode /pentest command (start or resume)
  references/
    start-and-resume.md          /pentest modes, resume re-validation, recording state
    understand-target.md         source access, domain and DDD docs, Target Model
    scope-and-environment.md     scope gate, refusing production, local vs staging
    tooling.md                   tool matrix per OWASP category, safe usage
    planning.md                  attack surface, user-tier ladder, authorization matrix
    attack.md                    order of operations, evidence, safety limits, triage
    reporting.md                 severity, IDs, finding quality bar, handoff
    retest.md                    the delta retest
    hardening.md                 hardening checklist & reminders (always on)
    ai-llm.md                    OWASP LLM Top 10 2026 for API pentests
    owasp-A01-… to owasp-A10-….md   one file per OWASP Top 10:2025 category
  assets/
    cwe-owasp-top-10-2025.tsv    CWE → category map (249 entries)
  templates/
    pentest-plan.md  pentest-report.md  findings-ledger.md  state.md
  scripts/
    check-prereqs.sh  new-report.sh  redact.sh
```

Scope — **In:** REST, GraphQL, gRPC-web, SOAP and webhook APIs; on staging, also the infrastructure, network and cloud configuration around them. **Out:** web UIs; local infrastructure as a target; denial of service; brute force. **AI features** are tested against the OWASP Top 10 for LLM Applications 2026 — and the Agentic Top 10 when the AI can call tools — and labeled alongside the web Top 10.

Attribution: the OWASP Top 10 and the OWASP Top 10 for LLM Applications are works of the OWASP Foundation ([CC BY 3.0](https://owasp.org/Top10/2025/) and [CC BY-SA 4.0](https://genai.owasp.org/top-10-for-llm-applications-2026/)). This skill paraphrases them for testing and links to the official pages.

## `qa` — smoke, sanity & regression testing with AI agents

[`qa`](skills/qa/SKILL.md) runs senior-QA smoke, sanity, and regression tests end-to-end — and refuses to touch production.

What makes it different:

- **Never production.** Tests run locally against a dedicated test database/infrastructure or on staging. Production URLs/credentials are refused; a shared development database is not treated as a test database.
- **Prerequisites before planning.** The skill settles environment, identities, front-end/device access, fixtures, sandboxes, spend caps, and models before any test cases are written.
- **Two-model workflow.** A frontier-model planner subagent prepares risk-based test cases. After you confirm the plan, cost-effective executor subagent(s) run them. Models are suggested from your available models and always confirmed with you.
- **Real personas.** Tests act as anonymous, free, paid/pro, customer, contributor, admin, owner, or whichever personas the product defines — through API and/or UI.
- **UI when there is a front-end.** Web gets measurable layout audits plus screenshots; Android/iOS use the driver/device tooling you name plus vision review of device screenshots. Margins/padding, responsive behaviour, overlap/clipping, tap targets, contrast, and empty/loading/error states are first-class findings.
- **Understands the domain.** Source, docs, API contracts, and DDD artifacts (including work produced by the [`ddd`](skills/ddd/SKILL.md) skill) become journeys, invariants, state-transition cases, and persona/entitlement matrices.
- **Tracked findings.** `QA-F-###` IDs live in a ledger under `docs/qa-reports/`. Fixes are verified by targeted sanity runs; releases get regression deltas against the last tested commit and UI baselines.
- **Start or resume with one command.** In OpenCode: `/smoke-test`, `/sanity-test`, `/regression-test`. `state.md` records stage, next action, models, and blockers so a run can stop and resume without repeating batches.
- **Credentials never enter the loop.** Test-account secrets stay outside the repo, are referenced by identity name, and are redacted from evidence/reports.

When to use: smoke-test a build before handing it over; sanity-test a change, a fix, or a named set of finding IDs; regression-test before a release; check key journeys as free vs paid users, API behaviour, and UI quality on web/mobile; retest QA findings after fixes.

| Invocation | What happens |
|---|---|
| `/smoke-test` | Start or resume a smoke run: critical paths stand up as each persona across API/UI |
| `/sanity-test` | Start or resume a focused run: a change, area, or named finding IDs, deep plus neighbours |
| `/regression-test` | Start or resume a regression run: fix verification, changed surface, new surface, UI baseline diff |
| `/smoke-test status` | Show the active run state; change nothing |
| `/sanity-test new` | Force a fresh sanity run (ledger kept) |
| `/regression-test verify QA-F-004 QA-F-009` | Target the run at those findings |
| `/sanity-test focus on checkout, paid user only` | Free text = instructions for this run |

How it works: **Understand** (Product Model: personas, journeys, rules, surfaces) → **Scope & environment** (production refused) → **Prerequisites & models** (frontier planner + cost-effective executor confirmed; vision probe for UI executors) → **Plan** (planner subagent writes cases; coverage and go/no-go reviewed with you) → **Execute** (executor subagent(s) act as each persona; evidence per verdict; cleanup) → **Report** (gate verdict, ledger update) → **Retest** (sanity verifies fixes; regression computes the delta).

Where artifacts live:

```
docs/qa-reports/
├── state.md                         active run: stage, next action, models, blockers
├── findings-ledger.md               every QA-F-### finding, with status
├── test-cases-<type>-YYYYMMDD.md    planner output, confirmed before execution
├── report-<type>-YYYYMMDD.md        the run report
├── ui-baseline.md                   page × viewport measurements (regression)
└── evidence/<type>-YYYYMMDD/<CASE>/ request/response captures + screenshots (git-ignored)
```

Existing manual QA under `docs/qa/` is read as a baseline; it is never renamed or rewritten by this skill.

```
skills/qa/
  SKILL.md
  commands/        smoke-test.md  sanity-test.md  regression-test.md
  references/      start-and-resume · test-types · understand-target
                   environment · tooling-and-models · planning
                   execution · ui-review · reporting · retest
  templates/       state · test-cases · report · findings-ledger · ui-baseline
  scripts/         check-prereqs · env-guard · new-run · redact
  assets/          ui-audit.js · vision-probe.png · vision-probe.answer.md
```

Scope — **In:** functional/API testing by default; web UI testing when a web front-end is reachable; mobile UI review through the user's runtime driver/device screenshots; smoke, sanity, and regression runs on dedicated local or staging environments. **Out:** production; shared development databases as test targets; security exploitation/pentesting (use the [`pentest`](skills/pentest/SKILL.md) skill); fixing code; load/stress testing unless explicitly scoped as a separate exercise.

## `web` — website & web app front-end, foundation first

[`web`](skills/web/SKILL.md) builds the front-end the way a site stays consistent: **typography and theme first** (`base.css` — reset + typography set once, element defaults, design tokens), then layouts and Atomic Design components (`app.css`). A page with no classes already reads correctly; classes only add brand. The `base.css` template is the modernization of the author's 2016 [aribase.css](https://aristorinjuang.com/aribase-css/) philosophy (one compact file, modern browsers only), rebuilt on `@layer`, `:where()`, tokens, `light-dark()`, and user-preference media queries.

What makes it different:

- **Budgets, enforced by audit.** 1–3 font families (default 2), weights 400/700, self-hosted woff2 (never a font CDN in production); one SVG icon family, `currentColor`, only the icons used; HTML entities over raw symbols; WebP/AVIF at proper sizes with dimensions. `assets/web-audit.js` measures all of it per page × viewport.
- **Decisions, not defaults.** Tailwind vs hand-written CSS by use case (Figma-designed and content surfaces → CSS; undesignated internal UI → Tailwind may win; hybrid recipe included). Vanilla TypeScript vs Angular/React/Vue by app shape — always TypeScript for authored code, legacy JS adapted in its own idiom, plain-JS-by-contract surfaces respected.
- **Designs are followed, not reinvented.** Figma (via MCP, with permission) → tokens → pixel-perfect, tracked in a slicing ledger that diffs the design on every run so new/changed components are caught automatically (`/web-slicing`, boxes/styles/pixels verified). No design → ask, or propose palette + scale and confirm before building.
- **Project contract wins.** Existing stylesheet names, token vocabularies, formatter configs, template standards, and test literals outrank this skill; adoption is a ratchet, never a rewrite. Generated output is CSP-clean (no inline styles/handlers/scripts).
- **UI tests after every visible change.** Measurable audit + vision-subagent screenshot review (model suggested from your available models, cost-effective OK, probe-passed) across 320/375/768/1280/1920 in light and dark — fix in the foundation and repeat until no Blocker/High remains. Recorded regression hands off to [`qa`](skills/qa/SKILL.md).
- **Performance is a gate, then a loop.** A Lighthouse gate on the production build closes every build (mobile ≥ 90, 100 as a no-trade-off stretch); `/web-improve-pagespeed` measures deployed sites read-only (authorized, public pages, medians of 3 runs), fixes in code, and verifies after you deploy — optional CrUX field data via `--psi` with consent.
- **Safe by construction.** Scripts detect and scaffold only: installs are printed pinned, never run; `--dry-run` everywhere; originals never overwritten by the image/minify helpers; credentials and `.env` values never read or printed; UI tests refuse production (the pagespeed flow is measurement-only).

When to use: new website/web app front-end; slicing a Figma (or other) design to HTML/CSS; writing or fixing CSS/HTML; re-skinning a theme; choosing Tailwind vs CSS or a framework; checking responsiveness, typography consistency, or spacing.

| Invocation | What happens |
|---|---|
| "new web project" | Orient → design gate → stack decisions → scaffold (`scripts/new-web.sh`) → foundation → build |
| "slice this Figma design" / `/web-slicing <url>` | Permission → ledger diff → tokens/assets/components for new+changed nodes → three-layer pixel verification |
| `/web-slicing verify` | Drift check only: re-export ledgered nodes, diff vs baseline + implementation, slice nothing |
| `/web-ui-test` (OpenCode) | Builder loop: measurable + vision at every viewport until clean; never production |
| `/web-ui-test <pages>` | Scope the loop to those pages |
| `/web-improve-pagespeed <url>` | Authorize → baseline (median of 3) → triage `PS-###` → fix in code → you deploy → `verify` closes rows; read-only production loads only, `--psi` field data on consent |
| "audit the front-end" | Read-only: prerequisites, audits, source lint, report — change nothing |

Where the work lives: the project's own front-end files (its contracted names), with readable sources beside their minified twins; slicing runs keep `docs/slicing/` (state + ledger, git-ignored evidence) and performance runs keep `docs/ui-tests/` (`PS-###` ledger, git-ignored Lighthouse evidence). The skill ships templates (`base.css`, `app.css`, specimen `index.html`/`app.js`, `fonts.css`, slicing + performance ledgers), seven scripts (prereqs, scaffold, minify, WebP, HTML source lint, Lighthouse, slicing scaffold), and eleven references (base/app CSS, typography, icons/media, HTML, Tailwind-vs-CSS, framework choice, performance, UI tests, slicing, pagespeed).

```
skills/web/
  SKILL.md                  frontmatter + house rules + workflow (incl. Lighthouse gate)
  commands/                 web-ui-test · web-slicing · web-improve-pagespeed
  references/               base-css · app-css · typography · icons-and-media · html
                            tailwind-vs-css · framework-choice · performance · ui-tests
                            slicing · pagespeed
  templates/                base.css · app.css · index.html · app.js · fonts.css · README.md
                            slicing-state · slicing-ledger · performance-ledger · pagespeed-report
  assets/web-audit.js       measurable house-rule audit incl. payload budget (browser eval)
  scripts/                  check-prereqs · new-web · minify-css · to-webp · check-html
                            lighthouse · new-slicing
```

Scope — **In:** semantic HTML, CSS, vanilla/framework front-ends, CMS themes, responsive + dark-mode design, UI-test loops on local/staging, Figma slicing, production-build Lighthouse gates and read-only deployed-site measurement. **Out:** interactive production testing (use [`qa`](skills/qa/SKILL.md) on staging/local); backend/API work (use [`go`](skills/go/SKILL.md) and the API skills); replacing a project's contracted front-end conventions; deploying (always the user).

Attribution: the foundation philosophy comes from the author's [Aribase.css](https://aristorinjuang.com/aribase-css/) and CSS/HTML/[slicing](https://aristorinjuang.com/slicing-html/)/[Tailwind](https://aristorinjuang.com/tailwindcss/) articles; reset/modernization references include normalize.css and its successor modern-normalize, BrowserUX.css, Josh Comeau's modern reset, and Matt Brictson's hand-written stylesheet (all MIT/public-domain as noted in `references/base-css.md`); formatting follows the WordPress CSS Coding Standards unless the project config says otherwise.

Before publishing a change to any skill, run Snyk's scanner yourself and iterate until it reports no findings (needs a free `SNYK_TOKEN`):

```bash
uvx snyk-agent-scan@latest skills/web/SKILL.md
```

## License

MIT © Aristo Rinjuang
