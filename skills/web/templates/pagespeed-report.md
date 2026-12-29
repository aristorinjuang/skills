# PageSpeed report — {{TARGET}} — {{DATE_ISO}}

## Summary

| Target | Preset | Perf | A11y | Best practices | SEO | LCP (ms) | CLS | TBT (ms) |
|---|---|---|---|---|---|---|---|---|
| _example.com/_ | _mobile_ | _92_ | _100_ | _96_ | _100_ | _2100_ | _0.02_ | _140_ |

Runs: _n_ per target/preset, _median/first-run_ reported. Environment:
_local production build / staging / deployed (authorized)_. Field data
(CrUX via `--psi`): _not requested / category per target_.

## Findings (PS-###)

| ID | Page | Opportunity | Est. savings | Class | Action |
|---|---|---|---|---|---|
| PS-001 | _/_ | _Unused CSS_ | _38 KB_ | _code_ | _Purge .card--legacy; regenerate minified twins_ |

## Fixes made in code

- _… (file paths, what changed, local re-measure)_

## Handed to the user (infrastructure / deploy)

- _… (CDN compression, cache headers, deploy of the fixes, then re-run
  `/web-improve-pagespeed verify`)_

## Accepted trade-offs

- _PS-### — reason (e.g. brand font worth its bytes; score 96 accepted)_

## Limitations

- Lab data measures from this machine; field data (CrUX) only with
  `--psi` consent and only for sites with enough real traffic.
