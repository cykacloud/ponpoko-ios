/// TeX as people write it in GitLab, turned into MathML: a browser engine draws that by itself, without a library.
/// What it doesn't know it doesn't guess at: then there is no answer, and the source is shown instead.
public struct Formula {
    public static func mathML(_ tex: String, display: Bool) -> String? {
        var f = Formula(tex, display: display)
        guard let rows = try? f.table(until: nil) else { return nil }
        let inside = rows.count == 1 && rows[0].count == 1 ? row(rows[0][0]) : grid(rows, rows.contains { $0.count > 1 } ? .pairs : .middle)
        return "<math display=\"\(display ? "block" : "inline")\">\(inside)</math>"
    }

    private struct Unknown: Error {}
    private enum Face { case upright, bold, double, script, fraktur, sans, typed }
    private enum Side { case middle, left, pairs, given([Character]) }
    /// One thing of a formula. Limits stand over and under it rather than beside; a name as `log` keeps away from its neighbours.
    private struct Atom {
        var xml: String
        var limits = false
        var named = false
        var isSign: Bool { xml.hasPrefix("<mo>") || xml.hasPrefix("<mo ") }
        func ends(with signs: String) -> Bool { signs.contains { xml.hasSuffix("\($0)</mo>") } }
        var closes: Bool { isSign && ends(with: ")]}!⟩⌋⌉|‖′") }
        var opens: Bool { xml.hasPrefix("<mrow><mo fence") || isSign && ends(with: "([{⟨⌊⌈|‖") }
    }

    private let text: [Character]
    private var at = 0
    /// Large signs and limits over and under them, as in a formula on a line of its own.
    private var large: Bool
    private var face: Face?

    private init(_ tex: String, display: Bool) { text = Array(tex); large = display }

    // MARK: reading

    private var now: Character? { at < text.count ? text[at] : nil }
    private mutating func skip() {
        while let c = now, c.isWhitespace || c == "%" { if c == "%" { while let c = now, !c.isNewline { at += 1; _ = c } } else { at += 1 } }
    }
    private func ahead(_ word: String) -> Bool { let w = Array(word); return at + w.count <= text.count && Array(text[at..<at + w.count]) == w }
    /// The name after a backslash, already passed.
    private mutating func name() -> String {
        guard let c = now else { return "" }
        guard c.isASCII, c.isLetter else { at += 1; return String(c) }
        var out = ""
        while let c = now, c.isASCII, c.isLetter { out.append(c); at += 1 }
        if now == "*", ["operatorname"].contains(out) { out.append("*"); at += 1 }
        return out
    }
    private mutating func next(is name: String) -> Bool {
        skip()
        let start = at
        guard now == "\\" else { return false }
        at += 1
        if self.name() == name { return true }
        at = start
        return false
    }
    /// The words between two braces as they are.
    private mutating func words() throws -> String {
        skip()
        guard now == "{" else { throw Unknown() }
        at += 1
        var deep = 1, out = ""
        while let c = now {
            at += 1
            if c == "{" { deep += 1 } else if c == "}" { deep -= 1; if deep == 0 { return out } } else if c == "\\", let n = now, "{}$%&#_ ".contains(n) { out.append(n); at += 1; continue }
            out.append(c)
        }
        throw Unknown()
    }
    private mutating func option() -> String? {
        skip()
        guard now == "[", let end = text[at...].firstIndex(of: "]") else { return nil }
        defer { at = end + 1 }
        return String(text[at + 1..<end])
    }

    /// Cells and rows up to the end of an environment, or of the whole formula.
    private mutating func table(until end: String?) throws -> [[[String]]] {
        var rows: [[[String]]] = [[[]]]
        while true {
            rows[rows.count - 1][rows[rows.count - 1].count - 1] += try things()
            skip()
            if now == nil { if end == nil { break }; throw Unknown() }
            if now == "&" { at += 1; rows[rows.count - 1].append([]); continue }
            if next(is: "\\") { _ = option(); rows.append([[]]); continue }
            if let end, next(is: "end") { guard try words() == end else { throw Unknown() }; break }
            throw Unknown()
        }
        if rows.count > 1, rows.last == [[]] { rows.removeLast() }
        return rows
    }

    /// Everything up to what only somebody outside understands: a closing brace, `&`, a new row, `\right`.
    private mutating func things() throws -> [String] {
        var out: [String] = []
        let (large, face) = (large, face)
        defer { (self.large, self.face) = (large, face) }
        var before: Atom?
        while true {
            skip()
            guard let c = now, c != "}", c != "&" else { return out }
            if c == "\\" {
                let start = at
                at += 1
                let word = name()
                if ["\\", "right", "end", "middle"].contains(word) { at = start; return out }
                at = start
            }
            var one = try scripted()
            if one.xml.isEmpty { continue }
            if one.xml.hasPrefix("<mspace") { out.append(one.xml); continue }
            // a minus with nothing to take from belongs to what comes after it
            if ["<mo>−</mo>", "<mo>+</mo>", "<mo>±</mo>", "<mo>∓</mo>"].contains(one.xml), before.map({ $0.isSign && !$0.closes || $0.named }) ?? true { one.xml = one.xml.replacing("<mo>", with: "<mo form=\"prefix\">") }
            if let before, one.named && (!before.isSign || before.closes) || before.named && !one.isSign && !one.opens { out.append(Self.space(0.167)) }
            out.append(one.xml)
            before = one
        }
    }

    private mutating func scripted() throws -> Atom {
        var base = "^_'".contains(now ?? " ") ? Atom(xml: "<mrow></mrow>") : try atom()
        var up: [String] = [], down: String?
        while true {
            skip()
            if now == "^" { at += 1; up.append(try small()) }
            else if now == "_" { at += 1; down = try small() }
            else if now == "'" { var n = 0; while now == "'" { n += 1; at += 1 }; up.append("<mo>\(["′", "″", "‴"][min(n, 3) - 1])</mo>") }
            else if next(is: "limits") { base.limits = true } else if next(is: "nolimits") { base.limits = false } else { break }
        }
        let over = up.isEmpty ? nil : up.count == 1 ? up[0] : "<mrow>\(up.joined())</mrow>"
        base.xml = switch (over, down, base.limits) {
        case (nil, nil, _): base.xml
        case let (o?, d?, true): "<munderover>\(base.xml)\(d)\(o)</munderover>"
        case let (o?, nil, true): "<mover>\(base.xml)\(o)</mover>"
        case let (nil, d?, true): "<munder>\(base.xml)\(d)</munder>"
        case let (o?, d?, false): "<msubsup>\(base.xml)\(d)\(o)</msubsup>"
        case let (o?, nil, false): "<msup>\(base.xml)\(o)</msup>"
        case let (nil, d?, false): "<msub>\(base.xml)\(d)</msub>"
        }
        return base
    }

    /// What a command takes: a group, or the one thing that comes next.
    private mutating func argument() throws -> String {
        skip()
        if let c = now, c.isNumber { at += 1; return "<mn>\(c)</mn>" }
        return try atom().xml
    }
    private mutating func small() throws -> String {
        let was = large
        large = false
        defer { large = was }
        return try argument()
    }

    private mutating func atom() throws -> Atom {
        skip()
        guard let c = now else { throw Unknown() }
        at += 1
        switch c {
        case "\\": return try command(name())
        case "{":
            let inside = try things()
            skip()
            guard now == "}" else { throw Unknown() }
            at += 1
            return Atom(xml: Self.row(inside))
        case "}", "&", "^", "_", "#", "$": throw Unknown()
        case "~": return Atom(xml: Self.space(0.333))
        case "-": return Atom(xml: "<mo>−</mo>")
        case "*": return Atom(xml: "<mo>∗</mo>")
        case "(", ")", "[", "]", "|", "/": return Atom(xml: "<mo stretchy=\"false\">\(c)</mo>")
        case _ where c.isNumber:
            var number = String(c)
            while let n = now, n.isNumber || (n == "." && at + 1 < text.count && text[at + 1].isNumber) { number.append(n); at += 1 }
            return Atom(xml: "<mn>\(face == .upright ? number : String(number.map(dressed)))</mn>")
        case _ where c.isLetter:
            guard face == .upright else { return Atom(xml: "<mi>\(Self.safe(String(dressed(c))))</mi>") }
            var word = String(c)
            while let n = now, n.isLetter { word.append(n); at += 1 }
            return Atom(xml: "<mi mathvariant=\"normal\">\(Self.safe(word))</mi>")
        default: return Atom(xml: "<mo>\(Self.safe(String(c)))</mo>")
        }
    }

    private mutating func command(_ word: String) throws -> Atom {
        if let c = Self.greek[word] { return Atom(xml: word.first!.isUppercase ? "<mi mathvariant=\"normal\">\(c)</mi>" : "<mi>\(c)</mi>") }
        if let c = Self.signs[word] { return Atom(xml: "<mo>\(Self.safe(String(c)))</mo>") }
        if let c = Self.names[word] { return Atom(xml: "<mi mathvariant=\"normal\">\(c)</mi>") }
        if let c = Self.fences[word] { return Atom(xml: "<mo stretchy=\"false\">\(c)</mo>") }
        if let c = Self.sums[word] { return Atom(xml: "<mo>\(c)</mo>", limits: large) }
        if let c = Self.integrals[word] { return Atom(xml: "<mo>\(c)</mo>") }
        if let wide = Self.spaces[word] { return Atom(xml: Self.space(wide)) }
        if Self.functions.contains(word) { return function(word, limits: false) }
        if let said = Self.limits[word] { return function(said, limits: large) }
        if let sign = Self.accents[word] { return Atom(xml: "<mover accent=\"true\">\(try argument())<mo stretchy=\"\(sign.1)\">\(sign.0)</mo></mover>") }
        switch word {
        case "frac", "cfrac", "dfrac", "tfrac":
            let was = large
            large = word == "cfrac"
            defer { large = was }
            let (up, down) = (try argument(), try argument())
            let fraction = "<mfrac>\(up)\(down)</mfrac>"
            return Atom(xml: word == "frac" ? fraction : "<mstyle displaystyle=\"\(word != "tfrac")\">\(fraction)</mstyle>")
        case "binom", "dbinom", "tbinom":
            let (up, down) = (try small(), try small())
            return Atom(xml: "<mrow><mo>(</mo><mfrac linethickness=\"0\">\(up)\(down)</mfrac><mo>)</mo></mrow>")
        case "sqrt":
            if let root = option() {
                var f = Formula(root, display: false)
                let row = try f.things()
                guard f.now == nil else { throw Unknown() }
                return Atom(xml: "<mroot>\(try argument())\(Self.row(row))</mroot>")
            }
            return Atom(xml: "<msqrt>\(try argument())</msqrt>")
        case "left":
            var out = "<mrow>" + Self.fence(try delimiter())
            while true {
                out += Self.row(try things())
                if next(is: "middle") { out += Self.fence(try delimiter()); continue }
                guard next(is: "right") else { throw Unknown() }
                return Atom(xml: out + Self.fence(try delimiter()) + "</mrow>")
            }
        case "big", "bigl", "bigr", "bigm", "Big", "Bigl", "Bigr", "Bigm", "bigg", "biggl", "biggr", "biggm", "Bigg", "Biggl", "Biggr", "Biggm":
            let size = word.hasPrefix("bigg") ? 2.4 : word.hasPrefix("Bigg") ? 3.0 : word.hasPrefix("Big") ? 1.8 : 1.2
            return Atom(xml: "<mo stretchy=\"true\" minsize=\"\(size)em\" maxsize=\"\(size)em\">\(try delimiter())</mo>")
        case "text", "textrm", "textnormal", "mbox", "textit", "textbf", "texttt", "textsf":
            let style = ["textbf": " style=\"font-weight:bold\"", "textit": " style=\"font-style:italic\"", "texttt": " style=\"font-family:ui-monospace\""][word] ?? ""
            return Atom(xml: "<mtext\(style)>\(Self.safe(try words()).replacing(" ", with: "\u{A0}"))</mtext>")
        case "operatorname", "operatorname*": return function(Self.safe(try words()), limits: word.hasSuffix("*") && large)
        case "mathrm", "mathbf", "boldsymbol", "bm", "mathbb", "mathcal", "mathscr", "mathfrak", "mathsf", "mathtt", "mathit", "mathnormal":
            let was = face
            face = ["mathrm": .upright, "mathbf": .bold, "boldsymbol": .bold, "bm": .bold, "mathbb": .double, "mathcal": .script, "mathscr": .script, "mathfrak": .fraktur, "mathsf": .sans, "mathtt": .typed][word]
            defer { face = was }
            return Atom(xml: try argument())
        case "overline": return Atom(xml: "<mover>\(try argument())<mo stretchy=\"true\">‾</mo></mover>")
        case "underline": return Atom(xml: "<munder>\(try argument())<mo stretchy=\"true\">_</mo></munder>")
        case "overbrace": return Atom(xml: "<mover>\(try argument())<mo stretchy=\"true\">⏞</mo></mover>", limits: true)
        case "underbrace": return Atom(xml: "<munder>\(try argument())<mo stretchy=\"true\">⏟</mo></munder>", limits: true)
        case "overset", "stackrel": let (over, base) = (try small(), try argument()); return Atom(xml: "<mover>\(base)\(over)</mover>")
        case "underset": let (under, base) = (try small(), try argument()); return Atom(xml: "<munder>\(base)\(under)</munder>")
        case "xrightarrow", "xleftarrow":
            let under = option(), over = try small(), arrow = "<mo stretchy=\"true\">\(word == "xrightarrow" ? "→" : "←")</mo>"
            guard let under, !under.isEmpty else { return Atom(xml: "<mover>\(arrow)\(over)</mover>") }
            var f = Formula(under, display: false)
            return Atom(xml: "<munderover>\(arrow)\(Self.row(try f.things()))\(over)</munderover>")
        case "phantom": return Atom(xml: "<mphantom>\(try argument())</mphantom>")
        case "boxed": return Atom(xml: "<mrow style=\"border:1px solid;padding:0.3em\">\(try argument())</mrow>")
        case "not":
            let sign = try atom().xml
            guard sign.hasPrefix("<mo"), let end = sign.range(of: "</mo>") else { throw Unknown() }
            return Atom(xml: sign.replacingCharacters(in: end, with: "\u{338}</mo>"))
        case "pmod": return Atom(xml: "<mrow>\(Self.space(1))<mo stretchy=\"false\">(</mo><mi mathvariant=\"normal\">mod</mi>\(Self.space(0.333))\(try argument())<mo stretchy=\"false\">)</mo></mrow>")
        case "bmod", "mod": return Atom(xml: "<mo lspace=\"0.3em\" rspace=\"0.3em\">mod</mo>")
        case "mathop": return Atom(xml: try argument(), limits: large)
        case "mathbin", "mathrel", "mathord", "mathopen", "mathclose", "mathpunct", "mathinner": return Atom(xml: try argument())
        case "displaystyle", "dsize": large = true; return Atom(xml: "")
        case "textstyle", "scriptstyle", "scriptscriptstyle": large = false; return Atom(xml: "")
        case "rm", "bf": face = word == "rm" ? .upright : .bold; return Atom(xml: "")
        case "tag": return Atom(xml: "\(Self.space(2))<mtext>(\(Self.safe(try words())))</mtext>")
        case "label": _ = try words(); return Atom(xml: "")
        case "nonumber", "notag", "hline", "relax", "allowbreak": return Atom(xml: "")
        case "color", "textcolor":
            let color = try words()
            guard color.wholeMatch(of: /#?[A-Za-z0-9]{3,20}/) != nil else { throw Unknown() }
            let inside = word == "textcolor" ? try argument() : Self.row(try things())
            return Atom(xml: "<mstyle style=\"color:\(color)\">\(inside)</mstyle>")
        case "begin": return Atom(xml: try environment(words()))
        default: throw Unknown()
        }
    }

    private mutating func environment(_ word: String) throws -> String {
        let plain = word.hasSuffix("*") ? String(word.dropLast()) : word
        var sides: [Character] = []
        if plain == "array" { _ = option(); sides = try words().filter { "lcr".contains($0) } } else if plain == "alignedat" || plain == "alignat" { _ = try words() }
        let (was, letters) = (large, face)
        defer { (large, face) = (was, letters) }
        large = ["aligned", "align", "alignedat", "alignat", "gathered", "gather", "split", "equation", "eqnarray", "dcases"].contains(plain)
        let rows = try table(until: word)
        func fenced(_ a: String, _ b: String) -> String { "<mrow>\(Self.fence(a))\(Self.grid(rows, .middle))\(Self.fence(b))</mrow>" }
        switch plain {
        case "matrix", "smallmatrix", "gathered", "gather", "equation": return Self.grid(rows, .middle)
        case "pmatrix": return fenced("(", ")")
        case "bmatrix": return fenced("[", "]")
        case "Bmatrix": return fenced("{", "}")
        case "vmatrix": return fenced("|", "|")
        case "Vmatrix": return fenced("‖", "‖")
        case "cases", "dcases": return "<mrow>\(Self.fence("{"))\(Self.grid(rows, .left))</mrow>"
        case "array": return Self.grid(rows, .given(sides))
        case "aligned", "align", "alignedat", "alignat", "split", "eqnarray": return Self.grid(rows, .pairs)
        default: throw Unknown()
        }
    }

    private mutating func delimiter() throws -> String {
        skip()
        guard let c = now else { throw Unknown() }
        at += 1
        if c == "." { return "" }
        if c == "<" { return "⟨" }
        if c == ">" { return "⟩" }
        if c != "\\" { return Self.safe(String(c)) }
        let word = name()
        guard let sign = Self.fences[word] ?? Self.signs[word] else { throw Unknown() }
        return String(sign)
    }

    // MARK: writing

    private static func safe(_ s: String) -> String { s.replacing("&", with: "&amp;").replacing("<", with: "&lt;").replacing(">", with: "&gt;") }
    private static func row(_ things: [String]) -> String { things.count == 1 && !things[0].isEmpty ? things[0] : "<mrow>\(things.joined())</mrow>" }
    private static func space(_ em: Double) -> String { "<mspace width=\"\(em)em\"/>" }
    private static func fence(_ sign: String) -> String { sign.isEmpty ? "" : "<mo fence=\"true\" stretchy=\"true\">\(sign)</mo>" }
    private func function(_ word: String, limits: Bool) -> Atom { Atom(xml: "<mi mathvariant=\"normal\">\(word)</mi>", limits: limits, named: true) }

    private static func grid(_ rows: [[[String]]], _ side: Side) -> String {
        let pairs = if case .pairs = side { true } else { false }
        let body = rows.map { cells in
            "<mtr>" + cells.enumerated().map { i, cell in
                let align = switch side {
                case .middle: "center"
                case .left: "left"
                case .pairs: i % 2 == 0 ? "right" : "left"
                case let .given(sides): ["l": "left", "r": "right"][i < sides.count ? sides[i] : "c"] ?? "center"
                }
                // a pair stands close around its sign, and away from the next pair
                let room = pairs ? (i % 2 == 0 ? "0.2em 0 0.2em \(i == 0 ? "0" : "2em")" : "0.2em 0") : "0.2em \(i == cells.count - 1 ? "0" : "0.5em") 0.2em \(i == 0 ? "0" : "0.5em")"
                return "<mtd style=\"text-align:\(align);padding:\(room)\">\(row(pairs && i % 2 == 1 ? ["<mi></mi>"] + cell : cell))</mtd>"
            }.joined() + "</mtr>"
        }.joined()
        return "<mtable\(pairs ? " displaystyle=\"true\"" : "")>\(body)</mtable>"
    }

    /// The letter in the face that is on: such letters have places of their own in Unicode, with a few left where they were before.
    private func dressed(_ c: Character) -> Character {
        guard let face, let v = c.unicodeScalars.first?.value, c.isASCII else { return c }
        if let own = Self.own[face]?[c] { return own }
        let (upper, lower, digit): (UInt32, UInt32, UInt32?) = switch face {
        case .upright: (65, 97, 48)
        case .bold: (0x1D400, 0x1D41A, 0x1D7CE)
        case .double: (0x1D538, 0x1D552, 0x1D7D8)
        case .script: (0x1D49C, 0x1D4B6, nil)
        case .fraktur: (0x1D504, 0x1D51E, nil)
        case .sans: (0x1D5A0, 0x1D5BA, 0x1D7E2)
        case .typed: (0x1D670, 0x1D68A, 0x1D7F6)
        }
        let place: UInt32? = switch v { case 65...90: upper + v - 65; case 97...122: lower + v - 97; case 48...57: digit.map { $0 + v - 48 }; default: nil }
        return place.flatMap(Unicode.Scalar.init).map(Character.init) ?? c
    }
    private static let own: [Face: [Character: Character]] = [
        .double: ["C": "ℂ", "H": "ℍ", "N": "ℕ", "P": "ℙ", "Q": "ℚ", "R": "ℝ", "Z": "ℤ"],
        .script: ["B": "ℬ", "E": "ℰ", "F": "ℱ", "H": "ℋ", "I": "ℐ", "L": "ℒ", "M": "ℳ", "R": "ℛ", "e": "ℯ", "g": "ℊ", "o": "ℴ"],
        .fraktur: ["C": "ℭ", "H": "ℌ", "I": "ℑ", "R": "ℜ", "Z": "ℨ"],
    ]

    // MARK: words

    private static func pairs(_ text: String) -> [String: Character] {
        Dictionary(text.split(whereSeparator: \.isWhitespace).compactMap { p in p.last.map { (String(p.dropLast()), $0) } }) { a, _ in a }
    }
    private static let greek = pairs("""
        alphaα betaβ gammaγ deltaδ epsilonϵ varepsilonε zetaζ etaη thetaθ varthetaϑ iotaι kappaκ varkappaϰ lambdaλ muμ nuν xiξ omicronο piπ varpiϖ rhoρ varrhoϱ sigmaσ varsigmaς tauτ upsilonυ phiϕ varphiφ chiχ psiψ omegaω digammaϝ
        GammaΓ DeltaΔ ThetaΘ LambdaΛ XiΞ PiΠ SigmaΣ UpsilonΥ PhiΦ PsiΨ OmegaΩ
        """)
    private static let names = pairs("infty∞ partial∂ nabla∇ hbarℏ ellℓ Reℜ Imℑ alephℵ bethℶ emptyset∅ varnothing∅ forall∀ exists∃ nexists∄ top⊤ bot⊥ angle∠ measuredangle∡ triangle△ degree° checkmark✓ square□ Box□ blacksquare■ imathı jmathȷ wp℘ $$ %% ## && __ S§ P¶ copyright© flat♭ sharp♯ natural♮ clubsuit♣ diamondsuit♢ heartsuit♡ spadesuit♠ ldots… dots… dotsc… cdots⋯ dotsb⋯ vdots⋮ ddots⋱ backslash\\")
    private static let signs = pairs("""
        times× cdot⋅ div÷ pm± mp∓ le≤ leq≤ leqslant⩽ ge≥ geq≥ geqslant⩾ ne≠ neq≠ lt< gt> approx≈ equiv≡ sim∼ simeq≃ cong≅ propto∝ asymp≍ doteq≐ triangleq≜ coloneqq≔ in∈ notin∉ ni∋ subset⊂ subseteq⊆ subsetneq⊊ supset⊃ supseteq⊇ cup∪ cap∩ uplus⊎ sqcup⊔ sqcap⊓ setminus∖ smallsetminus∖
        neg¬ lnot¬ land∧ wedge∧ lor∨ vee∨ oplus⊕ ominus⊖ otimes⊗ oslash⊘ odot⊙ to→ rightarrow→ leftarrow← gets← Rightarrow⇒ Leftarrow⇐ leftrightarrow↔ Leftrightarrow⇔ iff⟺ implies⟹ impliedby⟸ mapsto↦ longmapsto⟼ longrightarrow⟶ longleftarrow⟵ Longrightarrow⟹ Longleftarrow⟸ longleftrightarrow⟷ Longleftrightarrow⟺ uparrow↑ downarrow↓ updownarrow↕ Uparrow⇑ Downarrow⇓ nearrow↗ searrow↘ swarrow↙ nwarrow↖ hookrightarrow↪ hookleftarrow↩ rightharpoonup⇀ rightharpoondown⇁ leftharpoonup↼ rightleftharpoons⇌ rightsquigarrow⇝ leadsto⇝
        perp⊥ parallel∥ nparallel∦ mid∣ nmid∤ ast∗ star⋆ circ∘ bullet∙ dagger† ddagger‡ models⊨ vDash⊨ vdash⊢ dashv⊣ Vdash⊩ ll≪ gg≫ lll⋘ ggg⋙ prec≺ succ≻ preceq⪯ succeq⪰ lesssim≲ gtrsim≳ bowtie⋈ therefore∴ because∵ colon: prime′ diamond⋄ triangleleft◃ triangleright▹ wr≀ amalg⨿ smile⌣ frown⌢
        """)
    private static let fences = pairs("langle⟨ rangle⟩ lfloor⌊ rfloor⌋ lceil⌈ rceil⌉ lbrace{ rbrace} {{ }} lbrack[ rbrack] lvert| rvert| vert| lVert‖ rVert‖ Vert‖ |‖ lgroup⟮ rgroup⟯ ulcorner⌜ urcorner⌝")
    private static let sums = pairs("sum∑ prod∏ coprod∐ bigcup⋃ bigcap⋂ bigoplus⨁ bigotimes⨂ bigodot⨀ bigvee⋁ bigwedge⋀ biguplus⨄ bigsqcup⨆")
    private static let integrals = pairs("int∫ iint∬ iiint∭ oint∮ oiint∯")
    private static let spaces: [String: Double] = [",": 0.167, "thinspace": 0.167, ":": 0.222, ">": 0.222, "medspace": 0.222, ";": 0.278, "thickspace": 0.278, "!": -0.167, "negthinspace": -0.167, " ": 0.333, "\n": 0.333, "enspace": 0.5, "quad": 1, "qquad": 2]
    private static let functions: Set<String> = ["sin", "cos", "tan", "cot", "sec", "csc", "arcsin", "arccos", "arctan", "sinh", "cosh", "tanh", "coth", "log", "ln", "lg", "exp", "dim", "ker", "hom", "arg", "deg"]
    private static let limits = ["lim": "lim", "limsup": "lim\u{2009}sup", "liminf": "lim\u{2009}inf", "max": "max", "min": "min", "sup": "sup", "inf": "inf", "det": "det", "gcd": "gcd", "Pr": "Pr", "argmax": "arg\u{2009}max", "argmin": "arg\u{2009}min"]
    private static let accents: [String: (Character, Bool)] = [
        "hat": ("^", false), "widehat": ("^", true), "bar": ("¯", false), "vec": ("→", false), "overrightarrow": ("→", true), "overleftarrow": ("←", true), "dot": ("˙", false), "ddot": ("¨", false), "tilde": ("~", false), "widetilde": ("~", true),
        "check": ("ˇ", false), "breve": ("˘", false), "acute": ("´", false), "grave": ("`", false), "mathring": ("˚", false),
    ]
}
