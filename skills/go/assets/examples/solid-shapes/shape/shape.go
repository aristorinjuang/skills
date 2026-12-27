package shape

// Shape is anything with an area and a perimeter. New shapes join by
// implementing it — open for extension, closed for modification.
type Shape interface {
	Area() float64
	Perimeter() float64
}
