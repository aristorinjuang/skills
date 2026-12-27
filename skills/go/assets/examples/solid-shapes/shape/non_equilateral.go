package shape

// NonEquilateral is a shape described by two dimensions, a and b.
type NonEquilateral interface {
	Equilateral
	SetB(b float64)
}
