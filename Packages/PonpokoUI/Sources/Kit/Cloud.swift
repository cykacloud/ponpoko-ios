import Foundation
import GitLabAPI
import Observation
import Vault

/// Carries settings, questions and filters between the person's devices through their own iCloud. Only a build signed for
/// it can: in any other there is no such switch in the settings.
@Observable public final class Cloud {
    /// Whether the signature lets the app into iCloud.
    public let isThere: Bool
    @ObservationIgnored private let carrier: any Carrier
    @ObservationIgnored private var parcel: Parcel { Parcel(carrier) }
    @ObservationIgnored private weak var work: Workspace?
    @ObservationIgnored private var taking = false

    private final class Store: Carrier {
        func data(forKey key: String) -> Data? { NSUbiquitousKeyValueStore.default.data(forKey: key) }
        func set(_ data: Data?, forKey key: String) { NSUbiquitousKeyValueStore.default.set(data, forKey: key) }
    }
    #if DEBUG
    /// The same inside one device, for the tests: `-cloud here` at launch.
    private final class Here: Carrier {
        func data(forKey key: String) -> Data? { UserDefaults.standard.data(forKey: "cloud " + key) }
        func set(_ data: Data?, forKey key: String) { UserDefaults.standard.set(data, forKey: "cloud " + key) }
    }
    #endif

    init() {
        #if DEBUG
        if UserDefaults.standard.string(forKey: "cloud") == "here" { (isThere, carrier) = (true, Here()); return }
        #endif
        carrier = Store()
        isThere = NSUbiquitousKeyValueStore.default.synchronize()
    }

    private var isOn: Bool { isThere && work?.preferences.syncs == true }

    func serve(_ work: Workspace) {
        self.work = work
        guard isThere else { return }
        NotificationCenter.default.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.take() } }
        take()
    }

    /// Turned on by the person. What other devices have already sent wins; lists are put together, so nothing is lost.
    public func begin() {
        guard let work, isThere else { return }
        work.preferences.syncs = true
        if let theirs = parcel.preferences { work.preferences = work.preferences.arrived(from: theirs) }
        if let session = work.session { begin(session) }
        give(work.preferences)
    }
    private func begin(_ session: Session) {
        session.questions = Parcel.joined(parcel.questions(of: session.account) ?? [], session.questions)
        session.sieves = Parcel.joined(parcel.sieves(of: session.account) ?? [], session.sieves)
        give(session)
    }

    func give(_ preferences: Preferences) { if isOn, !taking { parcel.give(preferences) } }
    func give(_ session: Session) {
        guard isOn, !taking, !session.account.demo || carrier is Store == false else { return }
        parcel.give(session.questions, of: session.account)
        parcel.give(session.sieves, of: session.account)
    }

    /// Takes what another device has changed.
    func take() {
        guard isOn, let work else { return }
        taking = true
        defer { taking = false }
        if let theirs = parcel.preferences { let new = work.preferences.arrived(from: theirs); if new != work.preferences { work.preferences = new } }
        if let session = work.session { open(session) }
    }

    /// An account is opened: its lists may have changed elsewhere since.
    func open(_ session: Session) {
        guard isOn else { return }
        let was = taking
        taking = true
        defer { taking = was }
        if let theirs = parcel.questions(of: session.account) { session.questions = theirs }
        if let theirs = parcel.sieves(of: session.account) { session.sieves = theirs }
    }
}
