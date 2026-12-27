# Templates — destinations and substitution tokens

Copy with their final names (drop `.tmpl`). `scripts/new-project.sh`
does all of this mechanically; by hand, substitute only **this skill's
tokens** (below). Everything else in `{{ }}` belongs to another tool and
must survive verbatim:

- `.mockery.yml.tmpl` also contains **mockery's** variables
  (`{{.InterfaceDir}}`, `{{.InterfaceName}}`, `{{.Mock}}`, `{{.Template}}`).
- `Taskfile.yml.tmpl` contains **go-task's** variables
  (`{{.GOTOOLCHAIN_VERSION}}`, …) — with one exception: `{{.Module}}` in
  `.mockery.yml.tmpl` is this skill's token.

| Template | Destination | This skill's tokens |
|---|---|---|
| `types.go.tmpl` | `internal/domain/<pkg>/types.go` | `{{.Package}}`, `{{.Name}}` |
| `repository.go.tmpl` | `internal/domain/<pkg>/repository.go` | `{{.Package}}` |
| `service.go.tmpl` | `internal/domain/<pkg>/service.go` | `{{.Package}}` |
| `service_test.go.tmpl` | `internal/domain/<pkg>/service_test.go` | `{{.Package}}`, `{{.ModulePath}}` |
| `benchmark_test.go.tmpl` | `internal/domain/<pkg>/benchmark_test.go` | `{{.Package}}`, `{{.ModulePath}}` |
| `handler.go.tmpl` | `internal/api/handlers/handler.go` | `{{.HandlerPackage}}`, `{{.ModulePath}}` |
| `handler_test.go.tmpl` | `internal/api/handlers/handler_test.go` | `{{.HandlerModulePath}}`, `{{.ModulePath}}` |
| `Makefile.tmpl` | `Makefile` | — |
| `Taskfile.yml.tmpl` | `Taskfile.yml` | — |
| `.golangci.yml.tmpl` | `.golangci.yml` | — |
| `.mockery.yml.tmpl` | `.mockery.yml` | `{{.Module}}` |
| `ci.yml.tmpl` | `.github/workflows/ci.yml` | — |
| `AGENTS.md.tmpl` | `AGENTS.md` (new projects) | `{{.Project}}` |
| `agents-pointer.md.tmpl` | block pasted into an existing project's `AGENTS.md` | — |

Token meanings: `{{.Package}}` = domain package name (e.g. `widget`),
`{{.Name}}` = its main type (`Widget`), `{{.ModulePath}}` = full import
path of the domain package, `{{.HandlerPackage}}`/`{{.HandlerModulePath}}`
= the same for the handlers package, `{{.Module}}` = module path,
`{{.Project}}` = display name for the project title.
