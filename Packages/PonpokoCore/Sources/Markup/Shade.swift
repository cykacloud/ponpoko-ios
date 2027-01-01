import Foundation

/// A colour written in code the way GitLab reads it: `#1f6feb`, `RGB(31, 111, 235)`, `HSL(212, 84%, 52%)`.
public struct Shade: Sendable, Hashable {
    public var red: Double, green: Double, blue: Double, alpha: Double

    public init?(_ text: String) {
        let text = text.trimmingCharacters(in: .whitespaces)
        if text.hasPrefix("#") {
            var digits = text.dropFirst().compactMap(\.hexDigitValue)
            guard digits.count == text.count - 1, [3, 4, 6, 8].contains(digits.count) else { return nil }
            if digits.count < 6 { digits = digits.flatMap { [$0, $0] } }
            let parts = stride(from: 0, to: digits.count, by: 2).map { Double(digits[$0] * 16 + digits[$0 + 1]) / 255 }
            (red, green, blue, alpha) = (parts[0], parts[1], parts[2], parts.count > 3 ? parts[3] : 1)
            return
        }
        guard text.count < 40, let m = text.wholeMatch(of: /(?i)(rgb|hsl)a?\(\s*([\d.]+)\s*,\s*([\d.]+)(%?)\s*,\s*([\d.]+)(%?)\s*(?:,\s*([\d.]+)(%?)\s*)?\)/),
              let a = Double(m.2), let b = Double(m.3), let c = Double(m.5) else { return nil }
        alpha = min(1, m.7.flatMap { Double($0) }.map { m.8 == "%" ? $0 / 100 : $0 } ?? 1)
        if m.1.lowercased() == "rgb" {
            guard m.4.isEmpty, m.6.isEmpty, max(a, b, c) <= 255 else { return nil }
            (red, green, blue) = (a / 255, b / 255, c / 255)
        } else {
            guard !m.4.isEmpty, !m.6.isEmpty, a <= 360, max(b, c) <= 100 else { return nil }
            let (s, l) = (b / 100, c / 100), h = a / 30
            func part(_ n: Double) -> Double { let k = (n + h).truncatingRemainder(dividingBy: 12); return l - s * min(l, 1 - l) * max(-1, min(k - 3, 9 - k, 1)) }
            (red, green, blue) = (part(0), part(8), part(4))
        }
    }
}
