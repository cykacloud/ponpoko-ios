# Runestone, with folding

A copy of [Runestone](https://github.com/simonbs/Runestone) 0.5.2 (`592434a`) by Simon B. Støvring, under its own MIT
[licence](LICENSE). The documentation, the example and the tests of the original aren't here; `Tests` are those of folding.

It is a copy because lines can't be hidden from the outside. What is different:

- `TextView/Folding`: `FoldService` knows which lines can be folded and which are, `FoldMarksController` draws the arrows in the
  gutter and the dots after a folded line.
- A hidden line has no height (`DocumentLineNodeData.foldCount`, `LineManager.hide` and `show`), and the layout, the caret and
  the arrow keys step over it (`LayoutManager`, `LineMovementController`).
- An edit, a selection, a search or a jump that reaches into a fold opens it (`TextInputView`, `TextView`).
- `TextView` got `setFoldRegions`, `setFoldLabels`, `foldSelectedLine`, `unfoldSelectedLine`, `foldAll` and `unfoldAll`.

To take a newer version, put its `Sources/Runestone` here without `Documentation.docc` and bring these changes over:
`git log -- Packages/Runestone` has them as a commit of their own.
