import SwiftUI
import UIKit

/// A field that gives its arrows and Escape to the list under it: SwiftUI's own keeps them to itself.
struct KeyField: UIViewRepresentable {
    enum Key { case up, down, escape, go }
    var prompt: String
    @Binding var text: String
    var pressed: (Key) -> Void

    final class Field: UITextField, UITextFieldDelegate {
        var pressed: (Key) -> Void = { _ in }
        var typed: (String) -> Void = { _ in }

        override var keyCommands: [UIKeyCommand]? {
            [UIKeyCommand.inputUpArrow, UIKeyCommand.inputDownArrow, UIKeyCommand.inputEscape].map { input in
                let c = UIKeyCommand(input: input, modifierFlags: [], action: #selector(command))
                c.wantsPriorityOverSystemBehavior = true
                return c
            }
        }
        @objc private func command(_ c: UIKeyCommand) { pressed(c.input == UIKeyCommand.inputUpArrow ? .up : c.input == UIKeyCommand.inputDownArrow ? .down : .escape) }
        @objc func changed() { typed(text ?? "") }
        // the field comes with the focus
        override func didMoveToWindow() { super.didMoveToWindow(); if window != nil { becomeFirstResponder() } }
        func textFieldShouldReturn(_ field: UITextField) -> Bool { pressed(.go); return false }
    }

    func makeUIView(context: Context) -> Field {
        let field = Field()
        field.font = .preferredFont(forTextStyle: .title3)
        field.adjustsFontForContentSizeCategory = true
        field.autocapitalizationType = .none
        field.autocorrectionType = .no
        field.returnKeyType = .go
        field.delegate = field
        field.addTarget(field, action: #selector(Field.changed), for: .editingChanged)
        field.setContentHuggingPriority(.required, for: .vertical)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }
    func updateUIView(_ field: Field, context: Context) {
        field.placeholder = prompt
        field.accessibilityLabel = prompt
        field.pressed = pressed
        field.typed = { text = $0 }
        if field.text != text { field.text = text }
    }
}
