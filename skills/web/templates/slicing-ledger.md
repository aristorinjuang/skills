# Slicing ledger — {{TARGET}}

Every Figma node sliced (or deliberately skipped) gets one row. A run
starts by diffing this ledger against the live file: rows missing from
the file are `removed`, nodes missing here are `new`, nodes whose
exported screenshot differs from the baseline are `changed`.

| Node ID | Name | Kind | Figma page / frame | Target files | Design version | Baseline evidence | Status | Diff % | Notes / assumptions |
|---|---|---|---|---|---|---|---|---|---|
| _example_ | _Button/Primary_ | _atom_ | _Components / Button_ | _app.css .btn--primary_ | _2026-…_ | _evidence/…png_ | _sliced_ | _0.4_ | _hover derived (not in design)_ |

Status values: `pending` · `sliced` · `changed` · `removed` · `skipped`
(with the reason in Notes) · `assumed` (screenshot-based or derived —
never silently presented as pixel-verified).

Kind values: `atom` · `molecule` · `organism` · `page` · `asset`
(icon/image export) · `token` (variable with no component).
