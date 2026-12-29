# HTML — semantic first, CSP-safe, template-aware

Load this reference when writing or changing markup (including server-rendered templates).

## Order of work

1. **Semantic HTML first, CSS second.** Write the page so it reads correctly with no stylesheet at all: landmarks (`header`, `nav`, `main`, `article`, `section`, `footer`), one `h1` per page, heading levels not skipped, lists as lists (navigation is a list of links, cards are list items in a grid — not `div` soup), `<figure>`/`<figcaption>` for media, `<address>`, `<time datetime>`.
2. Then style it: base.css makes raw HTML typographic; app.css adds brand and components. If unstyled HTML looks broken, the markup is wrong — fix the markup, not the CSS.
3. Inline tags (`a`, `span`, `img`, `strong`) inside block tags; block tags never inside inline ones.

## Rules

- **Entities over symbols** in source: `&copy;`, `&mdash;`, `&rarr;`, `&larr;`, `&hellip;`. (See `icons-and-media.md`.)
- **No inline styles, no inline handlers, no `javascript:` URLs, no `<style>`/`<script>` blocks in generated output.** Output must be CSP-clean (`script-src 'self'`): styles go in classes, behavior in external files with `defer`. The one classic exception — a server template measuring a user setting (a media ratio override) — belongs to the project's own layout, emitted through its sanctioned mechanism, never from generated or user content.
- **Forms**: `<label for="id">` matching the control's `id` (not `name`), controls grouped in `<p>` or `.field` wrappers, real `type`s (`email`, `tel`, `url`, `number`, `date`), `autocomplete` tokens, native validation first (let HTML5 validate; JS enhances, the server decides). Never disable native validation to "style" it.
- **Links**: `target="_blank"` only with `rel="noopener noreferrer"`. Share/meta tags (`og:title`, `og:description`, `og:image` 1200×630, `twitter:card`) on every public page; descriptions written per page, not duplicated boilerplate.
- **Images**: `alt`, `width`, `height`, `loading="lazy"` below the fold (see `icons-and-media.md`).
- **Comments** document a non-obvious contract only — never commented-out code.
- **Void elements** without a self-closing slash (`<img …>`, `<br>`, `<input …>`), attributes double-quoted, tag/attribute names lowercase — in server templates this is usually a hard test contract; follow the project standard.

## Server-rendered templates (Go `html/template`, Hugo, Jinja, ERB…)

Projects that ship server-rendered HTML unminified have a formatting contract, because every newline reaches the browser:

- Indent with the project standard (tabs are common) and **trim block-control actions** (`{{- define/range/if/end … -}}`) so indentation never leaks whitespace into output.
- **Inline runs stay on one line**: a newline between two inline elements renders as a visible space. Single-element conditionals around inline elements stay inline (`{{if .Image}}<img …>{{end}}`).
- Block conditionals get trimmed + indented; `define` blocks start and end at column 0.
- Preserve load-bearing literals verbatim (`style="display:none"` is asserted by tests in real projects — changing it breaks the suite, not just the look).
- i18n strings go through the project's translation function/key catalog; never hard-code UI copy in templates, and never let a translation inject markup (escape every piece; the engine splits around links).
- After reformatting templates, run the project's template/render tests and eyeball the rendered output for whitespace regressions.

## Generated and AI-authored HTML

Treat all generated markup as untrusted until validated: no scripts, handlers, `javascript:` URLs, raw-text elements, or assembled tag names; structure inside the project's allowlist (semantic tags, classes from the existing vocabulary). A CMS sanitizer or theme validator enforces this at the boundary — write output that passes it the first time, then verify with `scripts/check-html.sh`.

`check-html.sh` covers `.html`/`.htm`/`.gohtml` sources. Component files (`.vue`, `.tsx`, `.jsx`) are linted by the project's own component linters instead — same rules, project tooling.
