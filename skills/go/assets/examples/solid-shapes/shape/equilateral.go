package shape

// Equilateral is a shape described by a single dimension a.
// Circle (radius) and Square (side) are equilateral; Rectangle is not —
// it must never be forced to satisfy this interface.
type Equilateral interface {
	Shape
	SetA(a float64)
}
