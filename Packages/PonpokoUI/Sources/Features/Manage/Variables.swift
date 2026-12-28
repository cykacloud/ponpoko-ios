import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

struct VariablesScreen: View {
    var space: Space
    var body: some View {
        Things(title: T.variablesTitle, icon: .codeBlock, empty: T.variablesEmpty, about: T.variablesAbout, adds: T.variableNew,
               removal: .init(ask: { T.variableDeleteAsk(name: $0.key) }, text: T.commonNoReturn) { Calls.delete(in: space, variable: $0) },
               ask: { try await $0.all(Calls.variables(in: space)) }) { VariableRow(variable: $0) } sheet: { VariableEditor(space: space, variable: $0) }
    }
}

private struct VariableRow: View {
    var variable: GitLabAPI.Variable
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            IconTile(variable.isFile ? .fileText : .codeBlock, variable.isFile ? .blue : .indigo)
            VStack(alignment: .leading, spacing: 4) {
                Text(variable.key).font(Mono.body.weight(.medium)).lineLimit(2)
                if let about = variable.description, !about.isEmpty { Text(about).font(.subheadline).foregroundStyle(.secondary).lineLimit(2) }
                Flow(spacing: 10) {
                    Meta(variable.scope == "*" ? T.variableEverywhere : variable.scope, .server)
                    if variable.protected == true { Meta(T.variableProtected, .shieldCheck) }
                    if variable.hidden == true { Meta(T.variableHidden, .eyeOff) } else if variable.masked == true { Meta(T.variableMasked, .eyeOff) }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct VariableEditor: View {
    enum Seen: Hashable { case plain, masked, hidden }
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var space: Space
    var variable: GitLabAPI.Variable?
    @State private var key: String
    @State private var value: String
    @State private var about: String
    @State private var scope: String
    @State private var file: Bool
    @State private var guarded: Bool
    @State private var seen: Seen
    @State private var expands: Bool
    /// The value is under a cover until it is asked for: somebody may be looking over the shoulder.
    @State private var open: Bool

    init(space: Space, variable: GitLabAPI.Variable?) {
        self.space = space
        self.variable = variable
        _key = State(initialValue: variable?.key ?? "")
        _value = State(initialValue: variable?.value ?? "")
        _about = State(initialValue: variable?.description ?? "")
        _scope = State(initialValue: variable?.scope ?? "*")
        _file = State(initialValue: variable?.isFile ?? false)
        _guarded = State(initialValue: variable?.protected ?? true)
        _seen = State(initialValue: variable?.hidden == true ? .hidden : variable?.masked == true ? .masked : .plain)
        _expands = State(initialValue: variable.map { $0.raw == false } ?? false)
        _open = State(initialValue: variable == nil || variable?.hidden == true)
    }

    /// The server hides only a long enough word in one line, and says so in its own way too late.
    private var badMask: Bool { seen != .plain && !value.isEmpty && (value.count < 8 || value.contains(where: \.isWhitespace)) }

    var body: some View {
        EditSheet(variable == nil ? T.variableNew : T.commonEdit, confirm: variable == nil ? T.commonCreate : T.commonSave, ready: !key.isEmpty && !badMask, removal: variable.map { v in .init(ask: T.variableDeleteAsk(name: v.key), T.commonNoReturn, work, session) { Calls.delete(in: space, variable: v) } }, save: save) {
            Section {
                CodeField(T.variableKey, "API_URL", text: $key)
                if open { CodeField(T.pipelineValue, variable?.hidden == true ? T.variableHiddenPrompt : "", text: $value, lines: 1...8) } else {
                    HStack {
                        Button(T.variableShow) { withAnimation { open = true } }
                        Spacer()
                        CopyButton(value, label: T.variableCopy)
                    }
                }
            } footer: { if badMask { Text(T.variableBadMask).foregroundStyle(Theme.bad.ink) } else if variable?.hidden == true { Text(T.variableHiddenText) } }
            Section {
                CodeField(T.variableScope, "*", text: $scope)
                TextField(T.issueDescription, text: $about, axis: .vertical).lineLimit(1...4)
            } footer: { Text(T.variableScopeHint) }
            Section {
                Picker(T.variableSeen, selection: $seen) {
                    if variable?.hidden != true { Text(T.variablePlain).tag(Seen.plain); Text(T.variableMasked).tag(Seen.masked) }
                    // it can be hidden for good only when it is made
                    if variable?.hidden == true || variable == nil && session.server.has(.hiddenVariables) { Text(T.variableHidden).tag(Seen.hidden) }
                }
                Switch(T.variableProtected, T.variableProtectedText, $guarded)
                Switch(T.variableFile, T.variableFileText, $file)
                Switch(T.variableExpands, T.variableExpandsText, $expands)
            } footer: { Text(seen == .plain ? T.variablePlainText : seen == .masked ? T.variableMaskedText : T.variableHiddenText) }
        }
    }

    private func save() async -> Bool {
        var fields: [String: JSON] = ["variable_type": .string(file ? "file" : "env_var"), "protected": .bool(guarded), "raw": .bool(!expands), "environment_scope": .string(scope.isEmpty ? "*" : scope), "description": .string(about)]
        if variable?.hidden != true { fields["masked"] = .bool(seen != .plain) }
        if variable == nil || variable?.hidden != true || !value.isEmpty { fields["value"] = .string(value) }
        if let variable {
            if variable.key != key { fields["key"] = .string(key) }
        } else {
            fields["key"] = .string(key)
            if seen == .hidden { fields["masked_and_hidden"] = true; fields["masked"] = nil }
        }
        // `key` in the body of a change is a rename, and only the name in the address says which one it is
        guard await work.act(nil, { _ = try await session.gitlab.get(variable.map { Calls.update(in: space, variable: $0, fields) } ?? Calls.createVariable(in: space, fields)) }) else { return false }
        session.changes += 1
        return true
    }
}
