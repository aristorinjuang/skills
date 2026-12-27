# SOLID Shapes — a worked Go example

The same shapes program the go skill's `references/solid-in-go.md` walks
through, as runnable code. One file per object; dependencies point one
way (`infra/memory` → `user` → `shape`); `cmd/shapes/main.go` is the only
place concretions are wired. Every object was built test-first
(failing table test, then the minimum code to pass it).

```bash
go run ./cmd/shapes
go test ./...
go test -race ./...
```

| Principle | Where |
|---|---|
| Single responsibility | `user/guest.go` coordinates; the policy (`user/add_policy.go`, `equilateral_only.go`) judges; the repository (`infra/memory/memory.go`) persists |
| Open-closed | new shape = new file implementing `shape.Shape`; new rule = new `AddPolicy` |
| Liskov | `shape/shape_test.go`: one contract table over every implementation |
| Interface segregation | `user/shape_repository.go` (Guest: 1 method) vs `user/premium.go`'s wider view |
| Dependency inversion | interfaces at the consumer; `cmd/shapes/main.go` wires concretions |

Run the skill's gates against it (from the skill root, with the template
config and checker): `golangci-lint run ./...`, `go fix ./...`, and
`cd scripts/stylecheck && go run ./cmd/stylecheck ../../assets/examples/solid-shapes`.
