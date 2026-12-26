/// What Return does at the end of a line of a list or a quote.
public enum ListLine: Equatable, Sendable {
    /// The next line starts with this.
    case goesOn(String)
    /// Nothing was written after the sign, so the sign goes and the list is over.
    case ends

    /// `line` is what stands before the cursor. Nil when it's no list.
    public init?(after line: some StringProtocol) {
        let line = String(line)
        if let m = line.wholeMatch(of: /(\s*)([-*+])( +)(\[[ xX~]\] )?(.*)/) {
            self = m.5.isEmpty ? .ends : .goesOn("\(m.1)\(m.2)\(m.3)\(m.4 == nil ? "" : "[ ] ")")
        } else if let m = line.wholeMatch(of: /(\s*)(\d{1,9})([.)])( +)(\[[ xX~]\] )?(.*)/), let number = Int(m.2) {
            self = m.6.isEmpty ? .ends : .goesOn("\(m.1)\(number + 1)\(m.3)\(m.4)\(m.5 == nil ? "" : "[ ] ")")
        } else if let m = line.wholeMatch(of: /((?:> ?)+)(.*)/) {
            self = m.2.isEmpty ? .ends : .goesOn(String(m.1))
        } else { return nil }
    }
}
