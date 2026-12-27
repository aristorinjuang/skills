# Tools & models

Load this reference for the **Prerequisites** stage. Two jobs: prove the tooling exists before it is needed, and settle — with the user — which model plans and which model executes. Nothing is installed and no model is assumed without consent.

---

## 1. Tools

1. Run `scripts/check-prereqs.sh --profile <local|staging> --front-end <web|mobile|none>` (add `--json` when a machine-readable result is easier to consume). Pass `--front-end` explicitly from the Product Model — `--front-end auto` only inspects the **current directory**, so it is valid only when run from the target project root. It prints a status table and exits non-zero when a required tool for that profile/front-end is missing.
2. Show the table to the user. **Ask before installing anything.** Prefer official package-manager installs, official release binaries, and Docker images; never `curl | bash`, never executables from unofficial sources.
3. Re-run until required tools for the planned execution route are present. A missing optional tool is not a blocker: it becomes a limitation in the plan and report.
4. Record tool versions that matter (browser driver, mobile driver) in `state.md`/report appendix.

A tool available only as a container or wrapper counts as present when described via `QA_<TOOL>_CMD` (tool id uppercased, dashes → underscores), e.g. `QA_PLAYWRIGHT_CLI_CMD="npx playwright-cli"`.

### Tool matrix

| Tool | Purpose | Required when |
|---|---|---|
| `git` | tested commit, regression delta | always |
| `curl`, `jq` | API steps, response assertions | always |
| `perl` | `scripts/redact.sh` | always |
| `docker` | local stack/scanners/mail catcher images | local profile when the stack uses containers |
| `playwright-cli` | web UI driving, snapshots, screenshots, console/network | web front-end in scope |
| `node`/`npx` | Playwright fallback, front-end tooling | web front-end (usually) |
| `gitleaks` | secret scan of evidence/reports | recommended |
| `adb` | Android device/emulator control + screenshots | Android in scope (unless another driver covers it) |
| `maestro` | Android/iOS flows + screenshots | if the user names Maestro as their driver |
| `xcrun` | iOS simulator control/screenshots | iOS in scope (unless another driver covers it) |
| `python3` | fixtures/probes | optional |
| `ffmpeg` | screen recording/video evidence | optional |

The script encodes the required/recommended tiers per profile and front-end; this table is the human explanation.

### Safe usage

- API steps: `curl` with explicit timeouts; secrets loaded from files into header/config files inside the same command (`-H @file`, `--config`) — never inline in argv, never `curl -v`/`--trace`/`set -x` on authenticated calls; bodies saved to the case evidence dir, then redacted before handoff.
- Browser: one named session/profile per persona (`playwright-cli -s=qa-<identity>`), so cookies never cross personas. Run the driver from the evidence workdir (snapshots/logs land in the redacted tree, not the repo root). Screenshots **can** contain secrets (catcher OTPs, key pages, token URLs) — never capture those screens; review every screenshot before handoff.
- Mobile: use only the driver/device the user named in stage 2. Capture screenshots through that driver; do not invent a parallel automation stack mid-run.
- DB/logs locally: read-only oracle checks (counts, states, audit lines) on the dedicated test DB only. Executor never writes SQL.

## 2. Discover the user's models

The skill must not hard-code provider model IDs. Get the list from the host:

- **OpenCode:** call the model-listing tool (`tools.opencode.models`; inside `execute`, use `tools.opencode.models(...)`, searching the `opencode` namespace first if needed). It returns active chat models grouped by provider with release dates and USD pricing when known.
- **Other hosts:** use whatever model-listing/config surface the agent exposes.
- **No listing available:** ask the user to type the planner and executor model references they want (`provider/model` style where applicable).

From the listing, exclude `deprecated` models; treat `alpha`/`beta` as usable only if nothing else fits, and say so.

## 3. Suggest, then ask

Build a shortlist per role and put it to the user (question UI when available, otherwise numbered options in chat). The user picks, types their own, or accepts the primary suggestion. Record the exact references (`provider/model`, plus variant if the host uses one) in `state.md`. Do not proceed to planning on an unconfirmed assumption.

### Planner (frontier)

Shortlist the newest flagship model per provider: latest release, full-size tier — deprioritize anything named `mini`, `flash`, `haiku`, `small`, `lite`, or distilled/quantized variants. Prefer strong reasoning/coding flagships. If pricing is shown, note it; "frontier" is a capability choice, cost is the user's to weigh.

### Executor (cost-effective, vision when UI)

Shortlist low-cost active models that support tool calling. When a front-end is in scope, vision is mandatory: prefer models/families known to accept images, then **prove it with the probe (§4)** — a catalogue name is not proof. If the listing shows no pricing, do not claim "cheapest"; present candidates as "small/fast tier" and let the user choose. The same model may serve both roles if the user prefers and it passes the probe.

### If the host cannot select subagent models

Some hosts run subagents on the session model with no override. If that is the case here, say so plainly before planning: the two-model split cannot be honoured on this host. Offer: proceed with the current model for both roles (recorded as a limitation), or stop. Never claim a frontier planner ran when it did not.

## 4. Vision probe (UI runs only)

Before UI execution, verify the executor can actually see:

1. Spawn the chosen executor model (or the candidate) with a minimal task: open `assets/vision-probe.png` and answer, verbatim: the text, the left/middle/right shapes and colours, and the digit count. No other tools needed.
2. Compare against `assets/vision-probe.answer.md`.
3. Record PASS/FAIL + model reference in `state.md`.

- **PASS** → UI visual cases may run.
- **FAIL / cannot receive images** → pick another executor, or run UI cases as measurable-only (`NOT RUN (vision unavailable)` for visual-judgment cases). Never let a non-vision model guess at screenshots from filenames or DOM text.
- Re-probe when the executor model changes on resume.

## 5. Spending caps

Ask and record (stage 3):

- **Target-side spend cap** — max paid *provider* operations (LLM generations, images, speech minutes, SMS sends) for the run, per category if the planner distinguishes them. Payment flows are **not** covered by a cap: they run only against sandbox/test-mode providers with fake funds and non-settling execution — never a live provider, real card, or settling charge — and a case needing real money movement is out of scope (stop for the user). No cap recorded = no paid provider calls allowed; cases needing spend are re-planned or cut with the user.
- **Agent budget shape** — planner (1 call) + executor batches. The plan estimates batches; if the host exposes per-call caps, agree a ceiling here too.

The executor checks the spend ledger before every paid call (`references/execution.md` §6). Caps exhausted → `NOT RUN (budget)`, reported honestly.

## 6. Hand-off

`state.md` after this stage: tools present/missing with dispositions, planner model, executor model, vision probe result (UI only), spend caps. Planning starts only when the user has confirmed models — that confirmation is part of the stage-4 go/no-go, not a formality.
