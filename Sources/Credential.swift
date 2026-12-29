import Foundation
import Security
import CryptoKit

/// Only the selected provider can use its Keychain item. A custom endpoint is
/// bound to its entire URL and never falls back to an official provider's key.
enum Credential {
    static func service(for voice: Voice) throws -> String {
        let url = try voice.url()
        var name = "io.github.twonly.SkyTalk." + voice.provider.rawValue
        if voice.provider == .compatible {
            let digest = SHA256.hash(data: Data(url.absoluteString.utf8))
            name += "." + digest.map { String(format: "%02x", $0) }.joined()
        }
        return name
    }
    private static func query(_ voice: Voice) throws -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrAccount as String: NSUserName(),
         kSecAttrService as String: try service(for: voice),
         kSecAttrSynchronizable as String: false]
    }
    static func check(_ value: String) throws {
        guard !value.isEmpty, value.utf8.count <= 2048,
              value.utf8.allSatisfy({ (33...126).contains($0) }) else { throw VoiceIssue.noKey }
    }
    static func save(_ value: String, for voice: Voice) throws {
        try check(value)
        var q = try query(voice)
        let data = Data(value.utf8)
        let updated = SecItemUpdate(q as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if updated == errSecSuccess { return }
        guard updated == errSecItemNotFound else { throw VoiceIssue.keychain }
        q[kSecValueData as String] = data
        guard SecItemAdd(q as CFDictionary, nil) == errSecSuccess else { throw VoiceIssue.keychain }
    }
    static func delete(_ voice: Voice) throws {
        let status = SecItemDelete(try query(voice) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw VoiceIssue.keychain }
    }
    static func exists(_ voice: Voice) -> Bool {
        guard var q = try? query(voice) else { return false }
        q[kSecReturnAttributes as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        return SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess
    }
    static func read(_ voice: Voice) throws -> String {
        var q = try query(voice)
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        q[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &result)
        if status == errSecItemNotFound { throw VoiceIssue.noKey }
        guard status == errSecSuccess, let data = result as? Data,
              let key = String(data: data, encoding: .utf8) else { throw VoiceIssue.keychain }
        try check(key)
        return key
    }
}
