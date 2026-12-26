import AuthenticationServices
import CryptoKit
import Foundation
import Security
import UIKit

struct Keychain: Credentials {
    private func query(_ key: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Bundle.main.bundleIdentifier ?? "Dobra",
            kSecAttrAccount as String: key,
        ]
    }
    func load(_ key: String) throws -> Data? {
        var lookup = query(key)
        lookup[kSecReturnData as String] = true
        var value: CFTypeRef?
        let status = SecItemCopyMatching(lookup as CFDictionary, &value)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = value as? Data else { throw DiscordError.vault }
        return data
    }
    func set(_ data: Data?, for key: String) throws {
        let lookup = query(key)
        guard let data else {
            let status = SecItemDelete(lookup as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else { throw DiscordError.vault }
            return
        }
        let attributes = [
            kSecValueData as String: data as Any,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly as Any,
        ]
        var status = SecItemUpdate(lookup as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(lookup.merging(attributes) { _, b in b } as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw DiscordError.vault }
    }
}

@MainActor
final class Authorization: NSObject, ASWebAuthenticationPresentationContextProviding {
    private var session: ASWebAuthenticationSession?
    private var continuation: CheckedContinuation<URL, Error>?
    private var attempt = UUID()
    private weak var window: UIWindow?
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        window ?? UIWindow()
    }
    private func urlSafe(_ data: Data) -> String {
        data.base64EncodedString().replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }
    private func random() throws -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        guard SecRandomCopyBytes(kSecRandomDefault, 32, &bytes) == errSecSuccess else {
            throw DiscordError.vault
        }
        return urlSafe(Data(bytes))
    }
    func cancel() {
        attempt = UUID()
        session?.cancel()
        finish(nil)
    }
    private func finish(_ url: URL?) {
        let pending = continuation
        session = nil
        continuation = nil
        if let url {
            pending?.resume(returning: url)
        } else {
            pending?.resume(throwing: DiscordError.cancelled)
        }
    }
    func connect(_ api: DiscordAPI, notice: Bool) async throws {
        cancel()
        let token = attempt
        let verifier = try random()
        let state = try random()
        let challenge = urlSafe(Data(SHA256.hash(data: Data(verifier.utf8))))
        let url = try api.config.authorize(state: state, challenge: challenge, notice: notice)
        window =
            UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }?.keyWindow
        guard window != nil else { throw DiscordError.cancelled }
        let callback: URL = try await withCheckedThrowingContinuation { pending in
            continuation = pending
            let web = ASWebAuthenticationSession(
                url: url, callbackURLScheme: URL(string: api.config.redirect)?.scheme
            ) { [weak self] url, _ in
                Task { @MainActor in
                    guard let self, self.attempt == token else { return }
                    self.finish(url)
                }
            }
            web.presentationContextProvider = self
            web.prefersEphemeralWebBrowserSession = true
            session = web
            if !web.start() { finish(nil) }
        }
        try Task.checkCancellation()
        guard token == attempt else { throw DiscordError.cancelled }
        let code = try api.config.validate(callback, state: state)
        try await api.login(code: code, verifier: verifier, notice: notice)
    }
}
