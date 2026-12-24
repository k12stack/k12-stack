import Foundation
import Security

/// Keeps the signed-in session in the Keychain. It is never written to UserDefaults, a file or a log,
/// and it stays on this device: it is not in backups and not in iCloud Keychain.
struct KeychainStore: Sendable {
    static let service = "org.k12stack.app"
    static let sessionAccount = "session"
    /// The word of a class a teacher opened on this device (0692). It is nobody's sign-in.
    static let classAccount = "class-device"

    private func base(_ account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: account,
        ]
    }

    func read(_ account: String) -> Data? {
        var query = base(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess else { return nil }
        return item as? Data
    }

    @discardableResult
    func save(_ data: Data, account: String) -> Bool {
        let query = base(account)
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            // Siri asks while the phone is locked in a pocket, so the session must be readable after the first unlock.
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var add = query
            for (key, value) in attributes { add[key] = value }
            return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
        }
        return status == errSecSuccess
    }

    func delete(_ account: String) {
        SecItemDelete(base(account) as CFDictionary)
    }
}
