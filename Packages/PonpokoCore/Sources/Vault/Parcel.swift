import CryptoKit
import Foundation
import GitLabAPI

/// Where things lie that go to the person's other devices. iCloud's store of small things in the app, a dictionary in tests.
public protocol Carrier: AnyObject {
    func data(forKey key: String) -> Data?
    func set(_ data: Data?, forKey key: String)
}

/// Settings, questions and filters as they travel between devices. Accounts and tokens never do: which account a question
/// is of is told by a print of its address and name, which means nothing to anybody else.
public struct Parcel {
    private let carrier: any Carrier
    public init(_ carrier: any Carrier) { self.carrier = carrier }

    private static let writer: JSONEncoder = { let e = JSONEncoder(); e.outputFormatting = .sortedKeys; return e }()

    public static func print(of account: Account) -> String {
        SHA256.hash(data: Data("\(account.instance.url.absoluteString.lowercased()) \(account.user.username.lowercased())".utf8)).prefix(12).map { String(format: "%02x", $0) }.joined()
    }

    private func read<T: Decodable>(_ key: String) -> T? { carrier.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) } }
    /// Written only when it is different: what has just come from another device isn't sent back to it.
    private func write(_ value: some Encodable, _ key: String) {
        guard let data = try? Self.writer.encode(value), data != carrier.data(forKey: key) else { return }
        carrier.set(data, forKey: key)
    }

    public var preferences: Preferences? { read("preferences") }
    public func give(_ preferences: Preferences) { write(Preferences().arrived(from: preferences), "preferences") }

    public func questions(of account: Account) -> [Question]? { read("questions " + Self.print(of: account)) }
    public func give(_ questions: [Question], of account: Account) { write(questions, "questions " + Self.print(of: account)) }

    public func sieves(of account: Account) -> [Sieve]? { read("filters " + Self.print(of: account)) }
    public func give(_ sieves: [Sieve], of account: Account) { write(sieves, "filters " + Self.print(of: account)) }

    /// Both lists in one: theirs in their order, then what is only here.
    public static func joined<T: Identifiable>(_ theirs: [T], _ mine: [T]) -> [T] { theirs + mine.filter { m in !theirs.contains { $0.id == m.id } } }
}
