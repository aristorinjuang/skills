// Command shapes wires the SOLID example together: every dependency
// flows from here, and nothing else in the program knows the concrete
// implementations. This is the one place concretions are named.
package main

import (
	"fmt"
	"os"

	"example.com/shapes/infra/memory"
	"example.com/shapes/shape/circle"
	"example.com/shapes/shape/rectangle"
	"example.com/shapes/shape/square"
	"example.com/shapes/user"
)

// must returns v, or exits with err. A composition-root convenience for
// the demo's known-valid literals — libraries return errors instead.
func must[T any](v T, err error) T {
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(2)
	}
	return v
}

func main() {
	repo := memory.NewMemory()

	guest := user.NewGuest(1, repo, user.NewEquilateralOnly())
	premium := user.NewPremium(2, repo)

	guest.AddShape(must(circle.NewCircle(3)))          // allowed: equilateral
	guest.AddShape(must(rectangle.NewRectangle(3, 4))) // denied: returns false, ignored here
	guest.AddShape(must(square.NewSquare(4)))          // allowed

	premium.AddShape(must(rectangle.NewRectangle(3, 4)))
	premium.AddShape(must(circle.NewCircle(3)))

	fmt.Printf("guest %d: areas=%.2f perimeters=%.2f\n", guest.ID(), repo.ShapeAreas(guest.ID()), repo.ShapePerimeters(guest.ID()))
	fmt.Printf("premium %d: areas=%.2f average=%.2f\n", premium.ID(), premium.ShapeAreas(), premium.AverageShapeArea())
}
