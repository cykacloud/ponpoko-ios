import Foundation
import GitLabAPI
import Security

/// Where credentials live: this device's Keychain, never in a backup or in iCloud. Readable after the first unlock,
/// because a background check for new to-dos runs with the phone locked.
public struct Keychain: Sendable {
    private let service: String
    /// Shared with the widgets, when the signature has a group for it.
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
}
