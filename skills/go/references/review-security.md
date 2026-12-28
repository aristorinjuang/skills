# Security review lens — OWASP Top 10:2025, read in Go

Loaded by the **security pass** of a code review (`references/review.md`). It
is a reading lens, not a test plan: for each category it says what to look for
in the changed Go code, what the secure shape is, and which CWEs the finding
cites. Nothing here is run against a system. When the change adds or alters a
running surface — an endpoint, authentication, payments, tenant boundaries —
the report says so and suggests the [`pentest`](../../pentest/SKILL.md) skill
on a local or staging environment as the next step; the review itself never
contacts anything.

**Credential values are out of scope for reading.** This lens names the shapes
of credential *handling*; it never asks you to look for, print, or copy a
credential value. A file whose name suggests a credential container was already
skipped by `scripts/review-scope.sh`. A credential-like literal you notice
inside ordinary code is reported by `file:line` only — never quoted, never
searched for.

---

## How to read a change with this lens

1. **Follow the data, one level deep.** For every changed handler, service, or
   repository function, find where its inputs come from (request path, query,
   body, headers, uploaded file, message queue, environment) and where its
   decisions go (database write, outbound call, response). A finding needs both
   ends in view.
2. **Trust boundaries first.** Where does an untrusted value cross into a
   trusted decision — an authorization check, a query, a shell, a template, a
   file path, an outbound URL? Those crossings are where the ten categories
   live.
3. **Check what already protects the code.** Before reporting, read the
   middleware, router group, validator, or policy that wraps the changed code.
   A missing check that a guard two levels up already applies is a false
   positive — say so in *Not reviewed* instead ("ownership enforced in
   `requireOwner`, not re-checked in the handler — fine").
4. **Prefer the question over the finding.** If you cannot tell whether a
   behaviour is intended, it goes to *Questions for you*, not to the findings.
5. **Name the CWE and the category.** `A0X:2025 — <name> · CWE-nnn` is the
   `Category` field of every security finding.

## A01:2025 — Broken Access Control

**Look for.** A handler that takes a resource identifier from the request (path,
query, body) and loads the record without binding it to the caller — no owner or
tenant predicate in the query, no ownership check before the write. A tenant,
organization, or user identifier read from request input instead of the
authenticated principal. A new route registered outside the group that applies
the authentication or authorization middleware. Authorization decided by hiding
a control in the UI, or by a role check performed on the client. Outbound
requests whose URL, host, or redirect target comes from request input without an
allow-list (SSRF). Cross-origin configuration allowing any origin together with
credentials. State-changing routes reachable by cookie-authenticated browsers
without cross-site-request protection. Raw, guessable identifiers where the
design in `docs/` calls for unguessable ones.

**Secure shape.** The caller's identity and tenant come from the verified
session or token; repository queries carry the owner predicate; authorization
is a named policy applied per route and covered by a test per role; outbound
targets come from a fixed allow-list with redirects refused.

**Typical CWE.** CWE-284, CWE-639 (IDOR), CWE-862 (missing authorization),
CWE-863 (incorrect authorization), CWE-306 (missing authentication for a
critical function), CWE-918 (SSRF).

## A02:2025 — Security Misconfiguration

**Look for.** Debug and profiling handlers (`net/http/pprof`, expvar)
registered on the public multiplexer. An `http.Server` without
`ReadHeaderTimeout`/`ReadTimeout`/`WriteTimeout`, or `http.DefaultClient` used
for outbound calls with no timeout. A `tls.Config` that skips certificate
verification or allows protocol versions below TLS 1.2. Permissive cross-origin
headers. Verbose error text or stack traces returned to clients. Development
flags that default to *on* (verbose logging, mock providers, disabled
authorization) and no explicit production setting. Static or default account
names in configuration (report the location only). A file server or upload
target whose root or filename comes from request input. Files or directories
created with group- or world-writable permission bits. Unneeded routes, methods,
or packages linked "for later".

**Secure shape.** Timeouts everywhere; TLS verified with a floor version;
profiling bound to localhost or behind authentication; one explicit,
reviewed production configuration; least-privilege file modes.

**Typical CWE.** CWE-16, CWE-1188 (insecure default initialization),
CWE-614 (`Secure` cookie attribute), CWE-693 (protection mechanism failure).

## A03:2025 — Software Supply Chain Failures

**Look for — in `go.mod`, `go.sum`, Makefile, CI workflows, Dockerfiles.** New
dependencies, weighed by: pre-1.0 or very recent releases, a name one edit away
from a popular module, a module path that is not the project's canonical
repository host, or a fork substituted through `replace`. `@latest` or an
unpinned version in any `go run`/`go install` used by Makefile or CI.
Verification disabled — `GOSUMDB=off`, `GONOSUMDB=*`, `GOFLAGS=-mod=mod`,
`GOPROXY=direct`, `GOINSECURE` — or a `toolchain`/`go` directive bump (it
decides what the next `go` command downloads and runs). Remote installers piped
into a shell; base images or actions pinned only to a mutable tag; workflows
that check out and run contributed code with elevated secrets. `//go:generate`
or build steps that fetch remote content at build time. Vendored code modified
by hand. `go.sum` lines removed without the matching requirement change.

**Secure shape.** Exact versions and commit-SHA pins, checksums verified,
official sources only, no verification switch turned off, `go mod verify`
clean.

**Typical CWE.** CWE-1104 (unmaintained components), CWE-1357 (reliance on
components with known vulnerabilities), CWE-494 (download without integrity
check), CWE-829 (functionality from an untrusted sphere).

## A04:2025 — Cryptographic Failures

**Look for.** `math/rand` or `math/rand/v2` for anything that must be
unpredictable — tokens, one-time codes, passwords, salts, nonces, invite or
voucher codes (only `crypto/rand` qualifies). Passwords stored under a fast
hash (MD5, SHA-1, SHA-256) instead of a password hash (Argon2id, scrypt,
bcrypt). Keys or secrets as literals in source (location only), keys derived
from a short input without a key-derivation function, a symmetric key reused
across environments. Block ciphers used without an authenticated mode or with a
fixed nonce. Certificate verification skipped on an outbound client. Plain HTTP
for a call that carries credentials or personal data. JSON Web Tokens accepted
without signature verification, with an unverified algorithm, or without
checking expiry, audience, and issuer. One-time codes that are too short,
never expire, are stored unhashed, are compared with `==` rather than a
constant-time comparison, or are returned in a response. Sensitive data written
to logs or responses in clear.

**Secure shape.** `crypto/rand`; a password hash with a work factor; an AEAD
(AES-GCM or ChaCha20-Poly1305) with a fresh nonce per message; verified TLS; a
token library that verifies signature and claims; short-lived, single-use,
hashed, constant-time-compared codes.

**Typical CWE.** CWE-261 (weak password hashing), CWE-296 (weak checksum),
CWE-319 (cleartext transmission), CWE-326 (inadequate key length), CWE-328
(weak hash), CWE-330 (insufficient randomness), CWE-338 (cryptographic PRNG
not used), CWE-916 (password recovery).

## A05:2025 — Injection

**Look for.** SQL, NoSQL, or ORM queries assembled from request input with
`fmt.Sprintf`, concatenation, or string interpolation before `Query`, `Exec`,
`Raw`, or a `Where` clause — placeholders and bound parameters are the safe
form. `os/exec` with a fixed program name is safe; a shell invoked as the
program (`sh -c`, `bash -c`) with request-derived text, or a request-derived
program name, is not. HTML rendered through `text/template`, `fmt.Fprintf` to
an `http.ResponseWriter`, or `html/template` with `template.HTML`/`template.JS`
casts applied to request data. Templates, regular expressions, or format
strings taken from request input. Redirect targets built from request input.
File paths joined with request input without a traversal guard (`..`
normalisation plus a prefix check, or an `os.Root`). Header values built from
request input. Untrusted data decoded with `encoding/gob` or `encoding/xml`, or
YAML decoded into untyped `any` with tags enabled. Errors from `strconv`,
`net/url`, or JSON decoding ignored, leaving a zero value in use. Type
assertions without the `, ok` form on data that came from a request.

**Secure shape.** Parameter binding end to end; `html/template` with no safe
casts on request data; fixed program names with separate arguments; path
containment; strict decoding into typed structs with unknown fields rejected;
errors checked at every parse.

**Typical CWE.** CWE-89 (SQL), CWE-79 (XSS), CWE-78 (OS command), CWE-94
(code), CWE-93 (CRLF), CWE-113 (response splitting), CWE-22 (path traversal,
when it reaches a file system), CWE-20 (improper input validation).

## A06:2025 — Insecure Design

**Look for.** A business rule enforced only in the client or the handler
rather than in the domain: a limit, a quota, a price, an eligibility rule. No
server-side cap on a valuable or expensive operation (code resend, redemption,
export, invitation). A workflow that lets one actor perform two steps the
design separates (approve your own request). A state transition reachable out
of order — compare the change with the invariants and state machines in
`docs/bounded-context-*.md`. Money or quantities handled as floating point, or
accepted as negative or zero where the domain forbids it. A new trust boundary
(an integration, a new category of personal data) with no threat noted in the
design. Non-idempotent handling of a delivery that can repeat. A check that
fails open by design — on error, the request proceeds as if authorized.

**Secure shape.** Invariants live in the domain layer and are reachable from
every entry point; limits are enforced server-side; valuable operations are
idempotent; the design documents the trust boundary.

**Typical CWE.** CWE-1059 (missing input validation), CWE-840 (business logic
errors), CWE-841 (workflow enforcement), CWE-770 (resource allocation without
limits).

## A07:2025 — Authentication Failures

**Look for.** Sign-in, one-time-code, and password-reset handlers without an
attempt limit, lockout, or backoff. Credentials compared with `==` rather than
a constant-time comparison. Session identifiers not rotated after sign-in or a
privilege change; tokens without expiry; no server-side invalidation on logout
or password change. Reset tokens that are reusable, unbound to the account, or
without expiry. An email or identifier change without re-verification. Errors
that reveal whether an account exists. Credentials accepted over plain HTTP.
Static or default accounts in configuration (location only). One-time codes
returned in a response body or written to logs. Multi-factor steps that can be
skipped by calling the step after them directly.

**Secure shape.** Attempt limits; constant-time comparison; rotation on
privilege change; expiry and invalidation; generic errors; hashed, single-use,
bound, time-limited codes; the password policy from NIST SP 800-63B (length
over composition, breached-password rejection, no forced rotation).

**Typical CWE.** CWE-287 (improper authentication), CWE-307 (excessive attempt
restriction missing), CWE-384 (session fixation), CWE-613 (insufficient session
expiration), CWE-620 (unverified password change), CWE-640 (weak password
recovery), CWE-798 (hard-coded credentials — location only).

## A08:2025 — Software or Data Integrity Failures

**Look for.** A request struct decoded straight into a persistence or domain
model that carries system-owned fields (role, status, balance, tenant,
timestamps) — the caller can set them too; map through an explicit request type
with an allow-list of fields. Untrusted data deserialized with `encoding/gob`,
`encoding/xml`, or untyped YAML. Webhooks, callbacks, or queued events accepted
without a signature check and without replay protection. CI or build steps that
pull code or images without a pin or checksum. Uploads accepted without a type,
size, and destination check, or stored under a caller-chosen name. `unsafe`
or `//go:linkname` introduced. Integrity-checked data (checksums, signed
payloads) where the check result is ignored.

**Secure shape.** Explicit request types mapped field by field into domain
commands; signatures with a timestamp and nonce on every inbound event; pinned
and verified build inputs; validated, renamed, contained uploads.

**Typical CWE.** CWE-345 (insufficient verification of authenticity),
CWE-353 (missing integrity check), CWE-502 (deserialization of untrusted
data), CWE-915 (mass assignment).

## A09:2025 — Security Logging & Alerting Failures

**Look for.** Sign-in, password change, multi-factor, privilege grant,
permission change, payment, export, and administration actions performed
without a log line that names the actor, the action, the target, and the
result. Errors discarded (`_ = err`) or logs silenced on a production path.
Log lines that include credentials, tokens, one-time codes, authorization
headers, or full request bodies with personal data. Request input written to
logs without newlines removed (log forging). Failures logged only at a level
that production filters out. No signal defined for repeated failures that
should alert someone.

**Secure shape.** Structured security events with actor, action, target,
result; nothing secret ever logged; an alert on repeated failure.

**Typical CWE.** CWE-117, CWE-223, CWE-532 (sensitive information in log
files), CWE-778 (insufficient logging).

## A10:2025 — Mishandling of Exceptional Conditions

**Look for.** An authorization or validation step that treats an error as
permission — a verification failure handled like "no token, therefore public",
or an early `return` that skips the check. Ignored errors: `_` for decoding,
parsing, `Close`, or `Rows.Err`; a checked value used after its parse failed.
Multi-step writes without a transaction, or with a transaction but no rollback
on the error path. `context.Background()` inside a handler, so nothing times
out or cancels. A panic path reachable from request input without a recovery
middleware that logs and answers generically. A fallback to a less secure path
when a dependency fails (cache down → permission check skipped). An unknown
enum or status value handled by continuing with the default.

**Secure shape.** Fail closed; every error checked; transactional writes with
rollback; request-scoped contexts; recovery middleware that logs and returns a
generic error; unknown values rejected.

**Typical CWE.** CWE-636 (not failing securely — fail open), CWE-703
(improper check of exceptional conditions), CWE-754, CWE-755, CWE-390
(detection of an error condition without action).

## When the change uses an LLM

If the diff touches a prompt, a model call, or a tool the model can invoke,
note it under *Questions for you* and in *Suggested next steps*: the OWASP Top
10 for LLM Applications applies on top of the ten categories above, and the
[`pentest`](../../pentest/SKILL.md) skill carries that lens (`references/ai-llm.md`)
for a live test on a testing environment. The review itself reads code only.

## Severity for a review finding

Severity is impact × reachability, judged from the code: what the change lets
someone do, and who can reach it (anonymous, lowest user tier, same tenant,
other tenant, administrator). State both in *Why it matters*. When reachability
depends on configuration you cannot see, lower the confidence — not the
severity — and write the question down.

Best-effort lens: written against the OWASP Top 10:2025 category definitions
and common Go idioms, not yet validated on a real incident set. Verify each
finding against the project in front of you, and record what this lens missed.
