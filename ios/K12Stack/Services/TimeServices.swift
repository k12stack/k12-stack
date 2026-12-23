import Foundation
import K12StackCore
import LocalAuthentication

/// Face ID (or Touch ID) for a clock-in, when the district asks for it (0320). The phone does the checking and tells
/// the district only yes; no face, fingerprint or measurement of one is ever sent or kept.
@MainActor
enum FaceCheck {
    static func confirm(_ reason: String) async -> Bool {
        let context = LAContext()
        context.localizedFallbackTitle = ""
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason)
        } catch {
            return false
        }
    }
}

/// Punches a shared phone or iPad keeps while it has no connection (0320). They hold an employee ID and a PIN or a
/// badge, so they are kept only in this device's Keychain, which iOS encrypts and leaves out of backups, and erased as
/// soon as the district has answered for each one. They are kept through a sign-out, because each is someone's pay.
enum KioskKeep {
    private static let account = "kiosk-punches"

    static func all() -> [TimeScreens.KeptPunch] {
        guard let data = KeychainStore().read(account) else { return [] }
        return (try? JSONDecoder().decode([TimeScreens.KeptPunch].self, from: data)) ?? []
    }

    /// False when the device couldn't keep it, so the screen can say so.
    static func add(_ punch: TimeScreens.KeptPunch) -> Bool {
        guard let data = try? JSONEncoder().encode(all() + [punch]) else { return false }
        return KeychainStore().save(data, account: account)
    }

    static func remove(_ answered: Set<String>) {
        guard !answered.isEmpty else { return }
        let left = all().filter { !answered.contains($0.ref) }
        if left.isEmpty {
            KeychainStore().delete(account)
        } else if let data = try? JSONEncoder().encode(left) {
            KeychainStore().save(data, account: account)
        }
    }
}
