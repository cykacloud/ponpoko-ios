import Demo
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import GitLabAPI

/// Made by gpg for these tests; its other half is gone.
private let armour = """
    -----BEGIN PGP PUBLIC KEY BLOCK-----

    mDMEazaQRxYJKwYBBAHaRw8BAQdALz3GRHRsO56YMC121XHYAem5R5nRBQ7RawWq
    Uh+Kdf+0HFNvcmEgTGluZCA8c29yYUBleGFtcGxlLmNvbT6IrwQTFgoAVxYhBHXl
    UE9OfFKEpxHlrIvfDvYya5j4BQJrNpBHGxSAAAAAAAQADm1hbnUyLDIuNSsxLjEy
    LDMsMgIbAwULCQgHAgIiAgYVCgkICwIEFgIDAQIeBwIXgAAKCRCL3w72MmuY+OiS
    AP9eSV0FzjEyyHNyG2k3HS3B3QVTto4JXq5JDtalg48iYAEAk6J4OOlFka5gpDbj
    CocGBkwMQPXKI1qP20+CJa0QhgY=
    =agzm
    -----END PGP PUBLIC KEY BLOCK-----
    """

@Suite struct OwnTests {
    private let gitlab = GitLab(Instance(url: URL(string: "https://gitlab.example")!), credential: nil, transport: Demo())
    private let line = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILeFaxglD/VXSfnzyq1eKZsgTFFkR021Dlq/AOyWi7Zk sora@studio"

    @Test func aStatusIsSetAndTakenOff() async throws {
        var mood = try await gitlab.get(Calls.mood)
        #expect(mood.words == "Watching the Geminids" && !mood.isBusy && !mood.isEmpty)
        mood.availability = "busy"
        mood = try #require(await gitlab.get(Calls.set(mood, for: .threeHours)))
        #expect(mood.isBusy && mood.clearStatusAt != nil)
        // without a new end the old one stays: that is a PATCH, a PUT would take it away
        #expect(Calls.set(mood, for: nil).method == .patch && Calls.set(Mood(message: "x"), for: nil).method == .put && Calls.set(mood, for: .day).method == .put)
        mood.message = "Later"
        mood = try #require(await gitlab.get(Calls.set(mood, for: nil)))
        #expect(mood.words == "Later" && mood.clearStatusAt != nil)
        #expect(try await gitlab.get(Calls.set(Mood(), for: nil)) == nil)
        #expect(try await gitlab.get(Calls.mood).isEmpty)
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
        #expect(GPGKey.read(armour) == .init(fingerprint: "75E5504F4E7C5284A711E5AC8BDF0EF6326B98F8", people: ["Sora Lind <sora@example.com>"]))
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

/// The same against a throwaway GitLab, as `AdminLiveTests`: it changes the status, the picture, the keys and the addresses
/// of whom the token belongs to.
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["PONPOKO_ADMIN_TOKEN"]?.isEmpty == false))
struct OwnLiveTests {
    let gitlab = GitLab(Instance(url: URL(string: ProcessInfo.processInfo.environment["PONPOKO_ADMIN_URL"] ?? "http://localhost:8929")!), credential: .token(ProcessInfo.processInfo.environment["PONPOKO_ADMIN_TOKEN"] ?? ""))

    @Test func aStatus() async throws {
        var mood = try #require(await gitlab.get(Calls.set(Mood(emoji: "coffee", message: "Away", busy: true), for: .threeHours)))
        #expect(mood.emoji == "coffee" && mood.words == "Away" && mood.isBusy && mood.clearStatusAt != nil)
        mood.message = "Later"
        mood = try #require(await gitlab.get(Calls.set(mood, for: nil)))
        #expect(mood.words == "Later" && mood.isBusy && mood.clearStatusAt != nil)
        let me = try await gitlab.get(Calls.me)
        #expect(try await gitlab.get(Calls.mood(of: me.id)).words == "Later")
        // set anew without an end: the one before must not stay
        mood = try #require(await gitlab.get(Calls.set(Mood(message: "Here"), for: nil)))
        #expect(mood.words == "Here" && !mood.isBusy && mood.clearStatusAt == nil)
        #expect(try await gitlab.get(Calls.set(Mood(), for: nil)) == nil)
        #expect(try await gitlab.get(Calls.mood).isEmpty)
    }

    @Test func aPicture() async throws {
        let canvas = try #require(CGContext(data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        canvas.setFillColor(CGColor(red: 0.4, green: 0.3, blue: 0.9, alpha: 1))
        canvas.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
        let out = NSMutableData(), target = try #require(CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(target, try #require(canvas.makeImage()), nil)
        #expect(CGImageDestinationFinalize(target))
        let address = try await gitlab.set(avatar: out as Data)
        #expect(address?.contains("/uploads/") == true)
        #expect(try await gitlab.get(Calls.me).avatarUrl == address)
    }

    @Test func keysAndAddresses() async throws {
        for old in try await gitlab.get(Calls.ownKeys) { try await gitlab.run(Calls.delete(key: old.id)) }
        for old in try await gitlab.get(Calls.ownGPG) { try await gitlab.run(Calls.delete(gpg: old.id)) }
        let line = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILeFaxglD/VXSfnzyq1eKZsgTFFkR021Dlq/AOyWi7Zk sora@studio"
        let made = try await gitlab.get(Calls.addKey("studio", line, for: .signing, until: "2027-06-01"))
        #expect(made.title == "studio" && made.use == .signing && made.expiresAt != nil && made.fingerprint == SSHKey.fingerprint(line))
        // the same one twice: the server says why not
        await #expect { _ = try await gitlab.get(Calls.addKey("again", line, for: .both, until: nil)) } throws: { if case Failure.invalid = $0 { true } else { false } }
        #expect(try await gitlab.get(Calls.ownKeys).map(\.id) == [made.id])
        try await gitlab.run(Calls.delete(key: made.id))
        #expect(try await gitlab.get(Calls.ownKeys).isEmpty)

        let key = try await gitlab.get(Calls.addGPG(armour))
        #expect(key.inside?.fingerprint == GPGKey.read(armour)?.fingerprint)
        #expect(try await gitlab.get(Calls.ownGPG).map(\.id) == [key.id])
        try await gitlab.run(Calls.delete(gpg: key.id))
        #expect(try await gitlab.get(Calls.ownGPG).isEmpty)

        let address = "sora-\(Int(Date.now.timeIntervalSince1970))@example.com", mail = try await gitlab.get(Calls.add(mail: address))
        #expect(mail.email == address && mail.confirmedAt == nil)
        #expect(try await gitlab.get(Calls.mails).contains { $0.id == mail.id })
        try await gitlab.run(Calls.delete(mail: mail.id))
        #expect(try await gitlab.get(Calls.mails).contains { $0.id == mail.id } == false)
        #expect(try await gitlab.get(Calls.ownMail).email?.isEmpty == false)
    }
}
