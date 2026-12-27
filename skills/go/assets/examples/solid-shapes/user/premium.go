package user

import "example.com/shapes/shape"

// premiumRepository is the consumer-side view Premium needs: persisting
// plus reading back. It is wider than Guest's Repository because Premium
// genuinely uses more — segregation follows the caller, not the
// implementation.
type premiumRepository interface {
	Repository
	Shapes(userID uint32) []shape.Shape
}

// shapesTotals sums the areas and perimeters of shapes.
func shapesTotals(shapes []shape.Shape) (areas, perimeters float64) {
	for _, s := range shapes {
		areas += s.Area()
		perimeters += s.Perimeter()
	}
	return areas, perimeters
}

// Premium is a user who may add any shape and read back statistics over
// everything they added.
type Premium struct {
	id   uint32
	repo premiumRepository
}

// ID returns the premium user's identifier.
func (p *Premium) ID() uint32 {
	return p.id
}

// AddShape persists s and reports that it did. Premium has no gate.
func (p *Premium) AddShape(s shape.Shape) bool {
	p.repo.AddShape(p.id, s)
	return true
}

// ShapeAreas returns the total area of the user's shapes.
func (p *Premium) ShapeAreas() float64 {
	areas, _ := shapesTotals(p.repo.Shapes(p.id))
	return areas
}

// ShapePerimeters returns the total perimeter of the user's shapes.
func (p *Premium) ShapePerimeters() float64 {
	_, perimeters := shapesTotals(p.repo.Shapes(p.id))
	return perimeters
}

// AverageShapeArea returns the mean area, or 0 with no shapes.
func (p *Premium) AverageShapeArea() float64 {
	shapes := p.repo.Shapes(p.id)
	if len(shapes) == 0 {
		return 0
	}
	areas, _ := shapesTotals(shapes)
	return areas / float64(len(shapes))
}

// AverageShapePerimeter returns the mean perimeter, or 0 with no shapes.
func (p *Premium) AverageShapePerimeter() float64 {
	shapes := p.repo.Shapes(p.id)
	if len(shapes) == 0 {
		return 0
	}
	_, perimeters := shapesTotals(shapes)
	return perimeters / float64(len(shapes))
}

// NewPremium creates a Premium backed by repo, which must not be nil.
func NewPremium(id uint32, repo premiumRepository) *Premium {
	return &Premium{id: id, repo: repo}
}
