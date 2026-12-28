import Observation
import Signs
import SwiftUI
import UIKit
import Vault

/// What the person has chosen about looks. A view that reads it is drawn again when it changes.
@Observable
public final class Look {
    public static let shared = Look()
    public var accent: Accent { get { Paint.shared.accent } set { Paint.shared.accent = newValue } }
    public var exactDates: Bool { get { Paint.shared.exactDates } set { Paint.shared.exactDates = newValue } }
    public var glow = true
    public var compact = false
    public var code = CodeTheme.xcode
    public var codeFace = CodeFace.jetbrains
    public var codeSize = 12.0
    public var codeWraps = false
    public var ligatures = true
    /// A change in two columns where there is room.
    public var splits = false
    public var indent = Preferences.Indent.file
    public var invisibles = false
    public var numbers = true
    private init() {}
}

/// Behind a screen: the system's plain ground with a breath of colour at the top, as in Health and Music. The colour says
/// something: a merge request's state, a project's own.
public struct Backdrop: View {
    @Environment(\.accessibilityReduceTransparency) private var plain
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    var glow: Color?
    var ground: Color

    public init(_ glow: Color? = nil, ground: Color = Theme.bg) { self.glow = glow; self.ground = ground }

    public var body: some View {
        ground
            .overlay(alignment: .top) {
                if let glow, Look.shared.glow, !plain, contrast != .increased {
                    LinearGradient(stops: [.init(color: glow.opacity(scheme == .dark ? 0.38 : 0.26), location: 0), .init(color: glow.opacity(scheme == .dark ? 0.14 : 0.1), location: 0.45), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom)
                        .frame(height: 380)
                        .animation(.smooth, value: glow)
                }
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}
