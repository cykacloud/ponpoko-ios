import Design
import SwiftUI
import Texts

/// A text settled by hand, in a sheet: what a list of choices can't say.
public struct HandEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var source: Source
    var title: String
    var done: (String) -> Void
    public init(_ title: String, text: String, path: String, done: @escaping (String) -> Void) {
        self.title = title
        self.done = done
        _source = State(initialValue: Source(text, path: path, editable: true))
    }

    public var body: some View {
        NavigationStack {
            SourceView(source)
                .ignoresSafeArea(.container)
                .safeAreaInset(edge: .bottom, spacing: 0) { if source.isTyping { KeyRow(source) } }
                .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { CloseButton() }
                    ToolbarItemGroup {
                        Button { source.undo() } label: { Image(icon: .undo) }.disabled(!source.canUndo).accessibilityLabel(T.editorUndo)
                        Button { source.redo() } label: { Image(icon: .redo) }.disabled(!source.canRedo).accessibilityLabel(T.editorRedo)
                    }
                    ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commonDone) { done(source.text); dismiss() }.disabled(!source.ready) }
                }
        }
        .interactiveDismissDisabled()
    }
}
