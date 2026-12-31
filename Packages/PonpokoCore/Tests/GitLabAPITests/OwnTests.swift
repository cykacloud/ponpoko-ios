import Demo
import Foundation
import Testing
@testable import GitLabAPI

@Suite struct OwnTests {
    private let gitlab = GitLab(Instance(url: URL(string: "https://gitlab.example")!), credential: nil, transport: Demo())
    private let line = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILeFaxglD/VXSfnzyq1eKZsgTFFkR021Dlq/AOyWi7Zk sora@studio"

    @Test func aStatusIsSetAndTakenOff() async throws {
        var mood = try await gitlab.get(Calls.mood)
        #expect(mood.words == "Watching the Geminids" && !mood.isBusy && !mood.isEmpty)
        mood.availability = "busy"
        mood = try await gitlab.get(Calls.set(mood, for: .threeHours))
        #expect(mood.isBusy && mood.clearStatusAt != nil)
        // without a new end the old one stays: that is a PATCH, a PUT would take it away
        #expect(Calls.set(mood, for: nil).method == .patch && Calls.set(Mood(message: "x"), for: nil).method == .put && Calls.set(mood, for: .day).method == .put)
        mood.message = "Later"
        mood = try await gitlab.get(Calls.set(mood, for: nil))
        #expect(mood.words == "Later" && mood.clearStatusAt != nil)
        #expect(try await gitlab.get(Calls.set(Mood(), for: nil)).isEmpty)
        #expect(Mood(emoji: "speech_balloon").isEmpty && !Mood(emoji: "coffee").isEmpty && !Mood(busy: true).isEmpty)
    }

    @Test func keysOfSSH() async throws {
        let keys = try await gitlab.get(Calls.ownKeys)
        // as `ssh-keygen -lf` says it
        #expect(keys[0].fingerprint == "SHA256:POBalfwHG1RysrC+HH8TxknNliebZlSkMVBfYLDvtZ8" && keys[0].sort == "ED25519" && keys[0].use == .both && keys[1].use == .auth)
        #expect(SSHKey.comment(line) == "sora@studio" && SSHKey.comment("ssh-rsa AAAA") == nil && SSHKey.sort("ssh-rsa AAAA") == "RSA" && SSHKey.sort("sk-ssh-ed25519@openssh.com AAAA") == "FIDO")
        #expect(SSHKey.isPublic(line) && SSHKey.isPublic("  \(line)\n"))
        for no in ["", "hello", "ssh-ed25519", "ssh-ed25519 hello", "ssh-rsa AAAAC3NzaC1lZDI1NTE5AAAAILeFaxglD/VXSfnzyq1eKZsgTFFkR021Dlq/AOyWi7Zk", "-----BEGIN OPENSSH PRIVATE KEY-----\nb3Blbn\n-----END OPENSSH PRIVATE KEY-----"] { #expect(!SSHKey.isPublic(no)) }
        await #expect(throws: Failure.self) { _ = try await gitlab.get(Calls.addKey("Again", line, for: .both, until: nil)) }
        try await gitlab.run(Calls.delete(key: 1))
        let new = try await gitlab.get(Calls.addKey("Again", line, for: .signing, until: "2027-05-01"))
        #expect(new.use == .signing && new.expiresAt != nil)
        #expect(try await gitlab.get(Calls.ownKeys).map(\.title) == ["Again", "Laptop"])
    }

    @Test func keysOfGPG() async throws {
        let key = try #require(try await gitlab.get(Calls.ownGPG).first)
        #expect(key.inside == .init(fingerprint: "68F046C9E2099D021589E7442390BDEB7B3D301B", people: ["Sora Lindqvist <sora@hoshi.example>"]))
        #expect(GPGKey.isPublic(key.key) && !GPGKey.isPublic(key.key.replacing("PUBLIC", with: "PRIVATE")) && !GPGKey.isPublic("words") && !GPGKey.isPublic("-----BEGIN PGP PUBLIC KEY BLOCK-----\n\nmDME\n-----END PGP PUBLIC KEY BLOCK-----"))
        try await gitlab.run(Calls.delete(gpg: 1))
        #expect(try await gitlab.get(Calls.ownGPG).isEmpty)
    }

    @Test func addressesAndThePicture() async throws {
        #expect(try await gitlab.get(Calls.ownMail).email == "sora@hoshi.example")
        #expect(try await gitlab.get(Calls.add(mail: "new@sky.example")).confirmedAt == nil)
        #expect(try await gitlab.get(Calls.mails).count == 3)
        let first = try await gitlab.set(avatar: Data([1, 2, 3])), second = try await gitlab.set(avatar: Data([4]))
        #expect(first != nil && first != second)
    }

    @Test func theirPagesOpenInside() {
        let lab = Instance(url: URL(string: "https://gitlab.example")!)
        for (address, part) in [("-/user_settings/ssh_keys", OwnPart.keys), ("-/profile/keys", .keys), ("-/user_settings/ssh_keys/12", .keys), ("-/user_settings/gpg_keys", .gpg), ("-/profile/emails", .emails)] {
            #expect(Place(url: lab.url.appending(path: address), on: lab) == .own(part))
        }
        #expect(Place(url: lab.url.appending(path: "-/user_settings/password/edit"), on: lab) == nil)
        for part in OwnPart.allCases { #expect(Place.own(part).address(on: lab).flatMap { Place(url: $0, on: lab) } == .own(part)) }
    }
}
