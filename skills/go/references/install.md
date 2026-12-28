# Install Go and switch versions

Loaded for the **install / switch** entry point. The method is Aristo Rinjuang's
`~/sdk` layout: every toolchain lives side by side in `~/sdk/goX.Y.Z`, and one
symbolic link at `/usr/local/go` decides which one `go` means. Switching is
re-pointing the link — no reinstalls, no PATH surgery per version.

## Who runs what (read this first)

An agent never changes the machine. Every install splits into **agent work**
— detection and explanation, all read-only — and **user work**: every command
that downloads, writes outside the project, or changes a setting is printed
for the user to run and verify.

| Step | Agent may run (read-only) | Only the user runs |
|---|---|---|
| Detect existing Go installs and tools | yes — `scripts/check-prereqs.sh` | — |
| Preview an install | yes — `scripts/install-go.sh <version> --dry-run` (no network, no writes) | — |
| Download + SHA-256-verify an archive from `go.dev/dl`, extract into `~/sdk/goX.Y.Z` | **never** — it prints `scripts/install-go.sh <version>` | yes |
| `go env -w GOPRIVATE=…` / `GOTOOLCHAIN=…` (host patterns only, no secrets) | **never** — it prints the command | yes |
| `go install <official-module>@<version>` for personal tools | **never** — it prints the pinned command | yes |
| Create/edit the link at `/usr/local/go` (`sudo ln …`) | **never** | yes — command is printed |
| Shell startup files (`.bash_profile`, `.zprofile`, `.zshrc`) | **never** | yes — snippet is printed |
| Windows System Variables / `GOROOT` GUI settings | **never** | yes — steps are printed |
| Any credential file | **never reads, writes, or asks for one** | yes, in their own editor |

If `/usr/local/go` exists as a **real directory** (not a symlink), stop. That is
an existing package-manager install; migrating it is a manual decision for the
user. Never delete a real `/usr/local/go` directory.

## 1. Detect first (read-only)

Run `scripts/check-prereqs.sh` from this skill. It reports the `go` on `PATH`,
`GOROOT`/`GOPATH`/`GOTOOLCHAIN`, every `~/sdk/go*` install, and common package
managers (Homebrew, mise, asdf) when present. Then reason about what you found:

- `go` already resolves into `~/sdk/goX.Y.Z` via `/usr/local/go` → you are on
  this layout; just add or switch versions.
- `go` comes from Homebrew/apt/mise/asdf → the machine works, but versions are
  managed by that tool. Propose migrating to `~/sdk` (keeps the old install
  until the user removes it) or defer to that tool's own switching. **Ask; never
  clobber a working setup.**
- No `go` at all → fresh install below.

Useful read-only probes: `command -v go`, `go version`,
`GOTOOLCHAIN=local go version` (the *bundled* toolchain, ignoring any
`go`/`toolchain` lines), `go env GOROOT GOPATH GOTOOLCHAIN GOPRIVATE GOSUMDB`.

## 2. Install one version into `~/sdk`

Print this command for the user to run — preview it yourself first with
`--dry-run`, which is read-only:

```bash
scripts/install-go.sh go1.27.5        # add --dry-run to preview
```

What it does, so you can explain it (and what to do by hand instead):

1. Pick the artifact for your OS/arch from the stable releases at
   `https://go.dev/dl/` (for example `go1.27.5.linux-amd64.tar.gz`;
   `darwin-arm64`, `windows-amd64` follow the same naming).
2. Verify the archive against go.dev's published sum **before** extracting.
   The sums live in the JSON feed at `https://go.dev/dl/?mode=json&include=all`
   (one entry per file, with its `sha256`); the script above parses the matching
   entry itself. The `include=all` matters: the plain feed lists only current
   stable releases, so legacy versions — the main reason for the `~/sdk`
   layout — are absent from it. By hand: download the archive, compute its hash
   (`sha256sum go1.27.5.linux-amd64.tar.gz`, or `shasum -a 256 …` on macOS),
   and compare it with the `sha256` of the `go1.27.5.linux-amd64.tar.gz`
   entry in that feed. (Note: appending `.sha256` to the archive URL does
   not work — go.dev serves an HTML page there, not a checksum file.)

   Never extract an unverified archive, and never work around a checksum
   failure by disabling checksum verification globally.
3. Extract into a **new** per-version directory (fresh installs refuse to
   overwrite):

   ```bash
   mkdir -p ~/sdk/go1.27.5
   tar -xzf go1.27.5.linux-amd64.tar.gz -C ~/sdk/go1.27.5 --strip-components=1
   ~/sdk/go1.27.5/bin/go version
   ```

Alternative when a working `go` already exists: the official version wrapper
(`golang.org/dl/goX.Y.Z`) downloads that toolchain into `~/sdk/goX.Y.Z` —
the user runs it; print the `go install` and `goX.Y.Z download` commands. It is
a one-time bootstrap from the Go project itself; everything project-side in
this skill stays pinned (see `references/tooling.md`).

## 3. Point `/usr/local/go` at the version (user runs)

After showing the exact commands and confirming `/usr/local/go` is a symlink
or absent (`ls -ld /usr/local/go`, `readlink /usr/local/go`), the user runs:

```bash
sudo ln -sfn "$HOME/sdk/go1.27.5" /usr/local/go
go version   # verify: must now print go1.27.5
```

Windows has no symlink step: the user adds `%USERPROFILE%\sdk\go1.27.5\bin`
to the `PATH` **System Variable** (the script prints the exact values). Keep
only one Go `bin` directory on `PATH` per machine.

## 4. Environment variables

`GOPATH` defaults to `~/go` and the `go` binary finds its own `GOROOT`, so
neither needs setting. The one piece people usually want is `PATH`. The agent
prints this snippet; the user pastes it into the right file for their shell
and sources it:

```bash
export GOPATH="$HOME/go"
export PATH="$GOPATH/bin:$PATH"
export PATH="$GOROOT/bin:$PATH"     # GOROOT resolves to /usr/local/go via the link
```

- Linux/bash: put it in `~/.bash_profile` (create it if missing) and add
  `source ~/.bash_profile` to `~/.bashrc`.
- macOS/zsh: put it in `~/.zprofile`.
- Windows: the same values go into System Variables (`GOPATH`, plus the
  `sdk` path on `PATH`).

**`GOROOT` — leave it unset, or keep it pointed at the link.** Setting
`GOROOT=/usr/local/go` is harmless *because* the link moves. Setting it to a
specific `~/sdk/goX.Y.Z` silently pins that version and breaks switching
(step 5). If a stale `GOROOT` is causing trouble, the fix is unsetting it or
repointing it at `/usr/local/go` — never a per-version edit.

## 5. Switch versions

```bash
scripts/switch-go-version.sh go1.26.4   # verifies ~/sdk/go1.26.4, prints the commands
```

The user re-runs the step-3 symlink command with the new target, then verifies
with `go version` **and** `GOTOOLCHAIN=local go version`. Old versions stay in
`~/sdk` — switching back is the same command. Nothing is uninstalled.

## 6. How this interacts with automatic toolchain switching

Since Go 1.21 the `go` command can switch toolchains by itself based on the
`go` and `toolchain` lines in a project's `go.mod`/`go.work`. This surprises
people who just repointed the symlink:

- `go version` inside a project may print a *newer* version than the symlink
  provides, because the project asked for it and Go downloaded/selected it.
  That is correct behaviour, not a broken install.
- `GOTOOLCHAIN=local go version` always shows what the symlink provides.
- To pin a project instead: `go get go@1.27.5` (manages both lines), or force
  a toolchain per command with `GOTOOLCHAIN=go1.27.5 go test …`.
- `GOTOOLCHAIN=local` disables switching entirely (the command refuses
  projects requiring a newer Go). `go env -w GOTOOLCHAIN=go1.27.5+auto` makes
  a given version the default floor — equivalent to replacing the bundled
  toolchain for switching purposes. It is a user-run command: print it, never
  run it.
- Debug any mystery with `GODEBUG=toolchaintrace=1 go version` (Go 1.24+):
  it prints exactly why the toolchain it picked was picked.

## 7. Private modules

In order of preference. The agent never handles the secret itself in any of
these — that is the point of the ordering.

1. **SSH instead of HTTPS (recommended).** The user adds a git URL rewrite
   (or clones with SSH URLs) so module fetches use their existing SSH keys /
   agent. No credential values ever enter a command line or chat.
2. **`GOPRIVATE` host patterns.** The agent prints, for the user to run, e.g.
   `go env -w GOPRIVATE=github.com/myorg/*,gitlab.com/myorg/*` (host/path
   patterns only — they contain no secrets). `GOPRIVATE` already implies
   no-proxy and no-sumdb for matching paths; suggest `GONOSUMDB`/`GONOPROXY`
   separately only for patterns `GOPRIVATE` does not cover. Verify afterwards
   with the read-only `go env GOPRIVATE`.
3. **Credential file — user-created only.** As a fallback the user may create
   `~/.netrc` (`_netrc` on Windows) in their own editor:

   ```text
   machine github.com
     login <your-user-name>
     password <paste-the-token-here-in-your-editor>
   ```

   The agent must not create, read, echo, or validate this file. The user
   types the value locally where the agent cannot see it.
4. **`GOINSECURE` — last resort.** Print `go env -w GOINSECURE="myhost.example"`
   for the user to run, for an internal host that cannot do HTTPS. Warn the
   user plainly: fetches to that host lose transport security. Prefer fixing
   the host.

Two traps worth knowing: toolchain downloads do **not** follow
`GOPRIVATE`/`GONOSUMDB` patterns, and they fail when checksum verification is
disabled wholesale — so "turn verification off" breaks toolchain switching
instead of fixing it. Scope any exception to the private host pattern above.
And most `go mod tidy` failures on private modules are simply membership:
confirm the user (or their SSH key/token) can actually read the repository.

## 8. Stay current (the daily check)

Before starting work, agents run `scripts/latest-go.sh`. It resolves the
latest stable release through the configured GOPROXY (falling back to
go.dev's feed) and compares it with the bundled toolchain and any
project `go`/`toolchain`/Makefile pins in the current directory. The
network check runs **at most once per local day per machine**: the
result is cached in `${XDG_CACHE_HOME:-~/.cache}/go-skill/latest-check`,
so same-day sessions reuse it without a network call (`--force`
re-checks now). Exit 1 means an update exists; the script prints the
offer text. Never bump unasked:

- **Machine:** print `scripts/install-go.sh <latest>` for the user, then
  `scripts/switch-go-version.sh <latest>` (section 5).
- **Project:** `go get go@<latest>` (updates the `go` and `toolchain`
  lines), `go mod tidy`, full tests, `make vulncheck`, and update the
  `GOTOOLCHAIN_VERSION` pins in Makefile/Taskfile to match. Patch bumps
  are routine maintenance; a minor-version bump is its own change —
  never mixed into feature work, so a regression bisects cleanly.

This is distinct from `govulncheck`: that reports vulnerabilities
reachable from your code at your current toolchain, and stays silent
when a newer release merely exists. Staying current is hygiene;
`govulncheck` is the safety net.

## 9. Where modules live

`go get`, `go mod tidy`, and `go mod download` populate one **system-wide
module cache** — `$(go env GOMODCACHE)`, by default `$GOPATH/pkg/mod`
(usually `~/go/pkg/mod`) — shared by every project on the machine. That
centralization is the difference from PHP's per-project `vendor/` or
Node's `node_modules/`: Go projects record *which versions* in
`go.mod`/`go.sum` and keep no library copies in git, so there is nothing
to gitignore. Editors (`gopls`) read the same cache directly.

Two consequences worth knowing:

- The cache's `cache/download` subtree mirrors the module-proxy
  protocol layout (`<module>/@v/list`, `.info`, `.mod`, `.zip`), which
  is why serving that directory over HTTP *is* a working module proxy —
  the basis of the offline-CI strategies in `references/tooling.md`.
- The cache grows. `go clean -modcache` removes it entirely (a
  re-download on next build; a user decision, never an agent's),
  separately from the build cache that `go clean -cache` clears.

## 10. Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `go version` ≠ what the symlink points at | Project `go`/`toolchain` lines auto-switching (step 6), or `GOROOT` env pinned to an old `~/sdk` dir | Compare with `GOTOOLCHAIN=local go version`; unset/fix `GOROOT`; `GODEBUG=toolchaintrace=1` |
| `go: command not found` in a new terminal | `PATH` snippet not in the shell's startup file | Step 4: right file per shell + source it |
| Two `go` binaries fight (`which -a go`) | Package manager install earlier on `PATH` than `/usr/local/go/bin` | One Go `bin` on `PATH`; remove the stale entry (user) |
| Editor/`gopls` uses a different version than the terminal | Editor launched before the switch, or its own `PATH` | Restart the editor; check `go version` inside its terminal |
| Toolchain download fails / checksum errors | Proxy or sumdb misconfiguration; blanket verification-off breaks toolchains | Fix `GOPROXY`/`GOSUMDB`; scope exceptions via `GOPRIVATE` patterns (step 7) |
| `module …: reading …: 404` on a private repo | No read access, HTTPS instead of SSH, or host not in `GOPRIVATE` | Step 7 in order; confirm membership first |
| `/usr/local/go` is a real directory | Package-manager install owns it | Stop and migrate manually; never delete it from the agent |
| Old version still runs after switching | Stale `GOROOT`, or a shell that hashed the old path | Fix `GOROOT` (step 4); `hash -r` in the current shell |

## 11. Uninstall / rollback

Switching *is* the rollback: repoint the link (step 5). To remove a version
entirely, the user deletes `~/sdk/goX.Y.Z` after confirming nothing points at
it. Keep at least the current version and the previous stable in `~/sdk`;
they are small, and bisecting a toolchain regression starts there.

## Verify the install

```bash
go version                          # the linked toolchain
GOTOOLCHAIN=local go version        # same, ignoring project lines
go env GOROOT GOPATH                # /usr/local/go (via link) and ~/go
echo "$PATH" | tr ':' '\n' | grep -n go   # exactly one Go bin entry, sensible order
```
