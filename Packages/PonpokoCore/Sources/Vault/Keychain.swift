import Foundation
import GitLabAPI
import Security

/// Where credentials live: this device's Keychain, never in a backup or in iCloud. Readable after the first unlock,
/// because a background check for new to-dos runs with the phone locked.
public struct Keychain: Sendable {
    /// The one of this app: shared with the widgets when the signature has a group for it.
    public static let shared = Keychain(group: Common.shared?.group)

    private let service: String
    private let group: String?

    public init(service: String = "ponpoko.credentials", group: String? = nil) {
        self.service = service
        self.group = group
    }

    public enum Problem: Error, Hashable, Sendable { case refused(OSStatus) }

    private func query(_ id: String?) -> [CFString: Any] {
        var q: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecUseDataProtectionKeychain: true]
        if let id { q[kSecAttrAccount] = id }
        if let group { q[kSecAttrAccessGroup] = group }
        return q
    }

    public func save(_ credential: Credential, for id: UUID) throws(Problem) {
        guard let data = try? JSONEncoder().encode(credential) else { throw .refused(errSecParam) }
        let q = query(id.uuidString)
        var status = SecItemUpdate(q as CFDictionary, [kSecValueData: data] as CFDictionary)
        if status == errSecItemNotFound {
            var new = q
            new[kSecValueData] = data
            new[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            status = SecItemAdd(new as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw .refused(status) }
    }

    public func credential(for id: UUID) -> Credential? {
        var q = query(id.uuidString)
        q[kSecReturnData] = true
        var found: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &found) == errSecSuccess, let data = found as? Data else { return nil }
        return try? JSONDecoder().decode(Credential.self, from: data)
    }

    public func remove(_ id: UUID) { SecItemDelete(query(id.uuidString) as CFDictionary) }

    /// The Keychain outlives a removed app. A first launch starts clean.
    public func removeAll() { SecItemDelete(query(nil) as CFDictionary) }

    /// Credentials saved before there was a group, or under another one, are moved into this one.
    public func gather() {
        guard let group else { return }
        var q: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecUseDataProtectionKeychain: true]
        q[kSecReturnAttributes] = true
        q[kSecReturnData] = true
        q[kSecMatchLimit] = kSecMatchLimitAll
        var found: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &found) == errSecSuccess, let items = found as? [[CFString: Any]] else { return }
        for item in items {
            guard let old = item[kSecAttrAccessGroup] as? String, old != group, let data = item[kSecValueData] as? Data, let id = (item[kSecAttrAccount] as? String).flatMap(UUID.init) else { continue }
            if credential(for: id) == nil {
                guard let saved = try? JSONDecoder().decode(Credential.self, from: data), (try? save(saved, for: id)) != nil else { continue }
            }
            // the old one is a refresh token too: two of them would drift apart
            SecItemDelete([kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecUseDataProtectionKeychain: true, kSecAttrAccount: id.uuidString, kSecAttrAccessGroup: old] as [CFString: Any] as CFDictionary)
        }
    }
}
