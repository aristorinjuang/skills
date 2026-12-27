# Vision probe — expected answer

Probe image: `vision-probe.png` (900×360, white background).

The executor model must answer verbatim:

- **Text (top line):** `QA VISION 7429`
- **Left shape:** red circle
- **Middle shape:** blue square
- **Right shape:** green triangle pointing up
- **Digit count in the text:** 4

Distractors to reject: any other number, swapped shape order, or a shape described as orange/purple/yellow. A PASS requires the text exactly `QA VISION 7429` and all three shapes with correct colours and positions.
