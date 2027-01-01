// Made by tools/common.py from common/colors.json. Don't edit it here.
import Foundation

public nonisolated extension CodeTheme {
    static let all: [CodeTheme] = [
        CodeTheme(id: "xcode", name: "Xcode",
            light: .init(paper: 0xFFFFFF, ink: 0x1F1F24, dim: 0x8A8F98, comment: 0x5D6C79, string: 0xC41A16, number: 0x1C00CF, word: 0x9B2393, type: 0x3900A0, function: 0x326D74, tag: 0xAD3DA4),
            dark: .init(paper: 0x1C1C1E, ink: 0xF2F2F5, dim: 0x7C8088, comment: 0x8A97A6, string: 0xFC6A5D, number: 0xD0BF69, word: 0xFC5FA3, type: 0xD0A8FF, function: 0x67B7A4, tag: 0xFC5FA3)),
        CodeTheme(id: "ponpoko", name: "Ponpoko",
            light: .init(paper: 0xFFFFFF, ink: 0x1B1922, dim: 0x7A7587, comment: 0x716C7D, string: 0x15803D, number: 0xA14E00, word: 0x7E22CE, type: 0x0E7490, function: 0x1D4ED8, tag: 0xB91C1C),
            dark: .init(paper: 0x15141A, ink: 0xEDECF1, dim: 0x85808F, comment: 0x8D8898, string: 0x8FD9A3, number: 0xF5B36B, word: 0xCDA6FF, type: 0x7DD3E0, function: 0x93B8FB, tag: 0xF59A92)),
        CodeTheme(id: "github", name: "GitHub",
            light: .init(paper: 0xFFFFFF, ink: 0x1F2328, dim: 0x6E7781, comment: 0x59636E, string: 0x0A3069, number: 0x0550AE, word: 0xCF222E, type: 0x953800, function: 0x6639BA, tag: 0x116329),
            dark: .init(paper: 0x0D1117, ink: 0xE6EDF3, dim: 0x7D8590, comment: 0x9198A1, string: 0xA5D6FF, number: 0x79C0FF, word: 0xFF7B72, type: 0xFFA657, function: 0xD2A8FF, tag: 0x7EE787)),
        CodeTheme(id: "solarized", name: "Solarized",
            light: .init(paper: 0xFDF6E3, ink: 0x586E75, dim: 0x7B8A8B, comment: 0x7B8A8B, string: 0x1F7A74, number: 0xB52A72, word: 0x657300, type: 0x946C00, function: 0x1F6FA8, tag: 0xB8410F),
            dark: .init(paper: 0x002B36, ink: 0x93A1A1, dim: 0x6C858D, comment: 0x6C858D, string: 0x2AA198, number: 0xE4569C, word: 0x9AAF00, type: 0xC99A15, function: 0x4AA3E0, tag: 0xE0652F)),
        CodeTheme(id: "monokai", name: "Monokai",
            light: .init(paper: 0xFAF9F5, ink: 0x2D2A2E, dim: 0x7C777D, comment: 0x7C777D, string: 0x8A6D00, number: 0x7A45C9, word: 0xC9184A, type: 0x0F7D92, function: 0x4B7A0C, tag: 0xC9184A),
            dark: .init(paper: 0x272822, ink: 0xF8F8F2, dim: 0x90908A, comment: 0x9A957F, string: 0xE6DB74, number: 0xBE95FF, word: 0xFF6A9B, type: 0x66D9EF, function: 0xA6E22E, tag: 0xFF6A9B)),
        CodeTheme(id: "nord", name: "Nord",
            light: .init(paper: 0xF4F6FA, ink: 0x2E3440, dim: 0x6B7588, comment: 0x6B7588, string: 0x4B7336, number: 0x8A4B80, word: 0x3E659B, type: 0x2B7672, function: 0x2F6E8C, tag: 0xA8404A),
            dark: .init(paper: 0x2E3440, ink: 0xE5E9F0, dim: 0x8894AB, comment: 0x8F9BB3, string: 0xA3BE8C, number: 0xC9A0C2, word: 0x81A1C1, type: 0x8FBCBB, function: 0x88C0D0, tag: 0xE08790)),
        CodeTheme(id: "dracula", name: "Dracula",
            light: .init(paper: 0xF8F8FC, ink: 0x282A36, dim: 0x6E7394, comment: 0x656B8E, string: 0x7A6A00, number: 0x6E3FC4, word: 0xB92A7F, type: 0x0C7787, function: 0x1E7D3A, tag: 0xB92A7F),
            dark: .init(paper: 0x282A36, ink: 0xF8F8F2, dim: 0x8A93BB, comment: 0x8A93BB, string: 0xF1FA8C, number: 0xBD93F9, word: 0xFF79C6, type: 0x8BE9FD, function: 0x50FA7B, tag: 0xFF79C6)),
    ]
}

/// Lines of a change, as most people see them and for those who don't tell red from green.
nonisolated enum ChangePaint {
    static let added: (light: UInt32, dark: UInt32) = (0x1A9E4B, 0x2EA85A)
    static let removed: (light: UInt32, dark: UInt32) = (0xD92D2D, 0xE5534B)
    static let addedDistinct: (light: UInt32, dark: UInt32) = (0x1A6FD4, 0x4A9BF5)
    static let removedDistinct: (light: UInt32, dark: UInt32) = (0xDB7100, 0xF08C2E)
}

/// The sixteen colours of a terminal.
nonisolated let terminalPaint: [(light: UInt32, dark: UInt32)] = [
    (0x3B3846, 0x8E8A9A), (0xB91C1C, 0xFB8A8A), (0x15803D, 0x5CD98A), (0x9A5B00, 0xF8BE4A), (0x1D5FD1, 0x86B4FF), (0x9D2FB0, 0xE79BF3), (0x0E7490, 0x6FD6E5), (0x55515F, 0xD8D6DF),
    (0x6E6A79, 0xABA7B6), (0xD12C2C, 0xFFA5A5), (0x1B8F47, 0x7EE8A4), (0xA96700, 0xFFD27A), (0x2F72EA, 0xA9CAFF), (0xB23FC6, 0xF2B9FA), (0x11869F, 0x97E7F2), (0x1B1922, 0xFFFFFF),
]
