# Performance ledger — {{TARGET}}

Lighthouse findings across runs, kept stable by `PS-###` ID so a later
`/web-improve-pagespeed verify` closes rows instead of re-reporting them.

| ID | Page | Preset | Metric / opportunity | Est. savings | Class | Status | Evidence | Notes |
|---|---|---|---|---|---|---|---|---|
| PS-001 | _/_ | _mobile_ | _Eliminate render-blocking resources_ | _1.2 s_ | _code_ | _open_ | _evidence/…_ | _inline critical CSS or defer_ |

Class values: `code` (fix in this repo) · `infrastructure` (yours: CDN,
compression, cache headers, TTFB) · `accepted` (deliberate trade-off,
reason in Notes).

Status values: `open` · `fixed (pending deploy)` · `verified fixed` ·
`reopened` · `accepted`.
