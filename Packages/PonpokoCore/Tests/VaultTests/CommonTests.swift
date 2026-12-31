import Foundation
import GitLabAPI
import Synchronization
import Testing
@testable import Vault

private func folder() -> URL { FileManager.default.temporaryDirectory.appending(path: "ponpoko-" + UUID().uuidString) }

@Test func theGroupIsFoundUnderAnyNameASignerGaveIt() {
    #expect(Common.names(known: [], profile: nil) == [Common.name])
    #expect(Common.names(known: [Common.name + ".ABCDE"], profile: ["com.apple.developer.team-identifier": "ABCDE", "com.apple.security.application-groups": ["group.other", "group.mine.ponpoko", "group.*"]])
        == [Common.name, Common.name + ".ABCDE", "group.mine.ponpoko", "group.other"])
    let found = Common.find { $0 == Common.name ? URL(filePath: "/tmp/g") : nil }
    #expect(found?.folder.path() == "/tmp/g/Ponpoko")
    #expect(Common.find { _ in nil } == nil)
}

@Test func rightsAreReadOutOfAProfile() throws {
    let plist = try PropertyListSerialization.data(fromPropertyList: ["Entitlements": ["com.apple.security.application-groups": ["group.a"]]], format: .xml, options: 0)
    let envelope = Data([0x30, 0x82, 0x00, 0xFF]) + plist + Data([0x00, 0x13, 0x37])
    #expect(Common.entitlements(envelope)?["com.apple.security.application-groups"] as? [String] == ["group.a"])
    #expect(Common.entitlements(Data("nothing".utf8)) == nil)
}

@Test func aLeaseIsHeldByOneAndOutlivesNobody() async throws {
    let place = folder(), inside = Mutex(0), most = Mutex(0)
    try await withThrowingTaskGroup(of: Void.self) { group in
        for _ in 0..<5 {
            group.addTask {
                try await Lease("a", in: place).hold {
                    let n = inside.withLock { $0 += 1; return $0 }
                    most.withLock { $0 = max($0, n) }
                    try await Task.sleep(for: .milliseconds(20))
                    inside.withLock { $0 -= 1 }
                }
            }
        }
        try await group.waitForAll()
    }
    #expect(most.withLock { $0 } == 1)
    // left by a process that was ended
    let lease = Lease("b", in: place)
    try Data().write(to: lease.file)
    try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSinceNow: -60)], ofItemAtPath: lease.file.path(percentEncoded: false))
    let started = Date.now
    try await lease.hold {}
    #expect(Date.now.timeIntervalSince(started) < 2 && !FileManager.default.fileExists(atPath: lease.file.path(percentEncoded: false)))
}

@Test func preferencesOfAnOlderVersionGetWhatIsNew() throws {
    var old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(Preferences())) as! [String: Any]
    for key in ["notifies", "news", "badge", "following", "searchable"] { old[key] = nil }
    old["cards"] = ["mine", "places"]
    old["known"] = ["attention", "reviews", "mine", "issues", "pipelines", "projects", "activity", "places"]
    let read = try JSONDecoder().decode(Preferences.self, from: JSONSerialization.data(withJSONObject: old))
    #expect(!read.notifies && read.news == Todo.Kind.allCases && read.following == .system && read.searchable)
    #expect(read.cards == [.mine, .places, .questions, .filters])
}
