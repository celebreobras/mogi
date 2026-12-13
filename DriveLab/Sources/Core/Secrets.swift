import Foundation
#if canImport(Security)
import Security
#endif

/// Guarda tokens no Keychain, compartilhado com a extensão pelo App Group.
///
/// A acessibilidade "após o primeiro desbloqueio" permite que o widget leia
/// o token com o iPhone bloqueado, situação comum durante o uso do CarPlay.
public struct SecretStore: Sendable {
    public static let shared = SecretStore(accessGroup: SharedStore.shared.isShared ? SharedStore.shared.groupID : nil)
    static let service = "DriveLab"

    public let accessGroup: String?
    /// `inMemory` é usado nos testes, sem tocar no Keychain.
    public let inMemory: Bool
    public init(accessGroup: String?, inMemory: Bool = false) {
        self.accessGroup = accessGroup
        #if canImport(Security)
        self.inMemory = inMemory
        #else
        self.inMemory = true
        #endif
    }

    nonisolated(unsafe) private static var memory: [String: String] = [:]
    private static let lock = NSLock()

    private func memoryRead(_ account: String) -> String? {
        Self.lock.lock(); defer { Self.lock.unlock() }
        return Self.memory["\(accessGroup ?? "-")/\(account)"]
    }

    private func memoryWrite(_ value: String?, _ account: String) {
        Self.lock.lock(); defer { Self.lock.unlock() }
        Self.memory["\(accessGroup ?? "-")/\(account)"] = (value?.isEmpty ?? true) ? nil : value
    }

    #if canImport(Security)
    private func query(_ account: String) -> [String: Any] {
        var q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: account,
        ]
        if let accessGroup { q[kSecAttrAccessGroup as String] = accessGroup }
        return q
    }

    public func read(_ account: String) -> String? {
        if inMemory { return memoryRead(account) }
        var q = query(account)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    public func write(_ value: String?, for account: String) -> Bool {
        if inMemory { memoryWrite(value, account); return true }
        SecItemDelete(query(account) as CFDictionary)
        guard let value, !value.isEmpty else { return true }
        var q = query(account)
        q[kSecValueData as String] = Data(value.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }
    #else
    public func read(_ account: String) -> String? { memoryRead(account) }
    @discardableResult
    public func write(_ value: String?, for account: String) -> Bool { memoryWrite(value, account); return true }
    #endif

    public static let panelTokenAccount = "panel.token"
    public static func commandAccount(_ id: String) -> String { "command.\(id)" }
}
