import CryptoKit
import Foundation
import LocalAuthentication
import Security

/// This phone's own key for releasing payment runs (Finance 0251). It is made inside the Secure Enclave and never
/// leaves it; it signs only after Face ID (or Touch ID), with the faces or fingers enrolled when it was made, so a
/// face added to the phone later voids it. There is no passcode fallback. The phone keeps only the Secure Enclave's
/// encrypted handle to the key, in the Keychain on this device (not in backups, not in iCloud Keychain), and the id
/// the district gave the key.
@MainActor
struct ReleaseSigner {
    enum Problem: Error {
        case noSecureEnclave
        case noFaceID
        case cancelled
        case notSetUp
        case failed
    }

    private static let handleAccount = "release-key"
    private static let idAccount = "release-key-id"
    private let keychain = KeychainStore()

    /// Whether this phone can hold a release key and has Face ID or Touch ID set up.
    static var isAvailable: Bool {
        guard SecureEnclave.isAvailable else { return false }
        var error: NSError?
        return LAContext().canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
    }

    /// "Face ID" or "Touch ID", for the words on the screen.
    static var biometryName: String {
        let context = LAContext()
        var error: NSError?
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
        return context.biometryType == .touchID ? "Touch ID" : "Face ID"
    }

    /// The district's id for this phone's key, when the phone has one.
    var keyID: String? {
        guard keychain.read(Self.handleAccount) != nil, let data = keychain.read(Self.idAccount) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// A new key. Nothing is kept until the district takes its public half (`keep`).
    func makeKey() throws -> SecureEnclave.P256.Signing.PrivateKey {
        guard Self.isAvailable else { throw Problem.noSecureEnclave }
        var error: Unmanaged<CFError>?
        guard let access = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly,
                                                          [.privateKeyUsage, .biometryCurrentSet], &error) else {
            throw Problem.failed
        }
        return try SecureEnclave.P256.Signing.PrivateKey(compactRepresentable: false, accessControl: access)
    }

    /// The public half, as the district keeps it: 65 bytes, uncompressed.
    static func publicKey(of key: SecureEnclave.P256.Signing.PrivateKey) -> Data {
        key.publicKey.x963Representation
    }

    @discardableResult
    func keep(_ key: SecureEnclave.P256.Signing.PrivateKey, id: String) -> Bool {
        keychain.save(key.dataRepresentation, account: Self.handleAccount) && keychain.save(Data(id.utf8), account: Self.idAccount)
    }

    func forget() {
        keychain.delete(Self.handleAccount)
        keychain.delete(Self.idAccount)
    }

    /// Asks for Face ID with `reason` (the run and its total), then signs `message`: 64 bytes, r then s.
    func sign(_ message: Data, reason: String) async throws -> Data {
        guard let handle = keychain.read(Self.handleAccount) else { throw Problem.notSetUp }
        let context = LAContext()
        context.localizedFallbackTitle = ""
        do {
            _ = try await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason)
        } catch let error as LAError {
            switch error.code {
            case .userCancel, .appCancel, .systemCancel, .userFallback: throw Problem.cancelled
            default: throw Problem.noFaceID
            }
        }
        do {
            let key = try SecureEnclave.P256.Signing.PrivateKey(dataRepresentation: handle, authenticationContext: context)
            return try key.signature(for: message).rawRepresentation
        } catch {
            // A face or finger was added or removed since the key was made: the Secure Enclave no longer opens it.
            throw Problem.notSetUp
        }
    }
}
