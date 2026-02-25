import Foundation
import CryptoKit

/// Manages Ed25519 device identity for secure gateway authentication
final class DeviceIdentity: @unchecked Sendable {
    nonisolated(unsafe) static let shared = DeviceIdentity()

    private var privateKey: Curve25519.Signing.PrivateKey?

    private init() {
        loadOrGenerateKey()
    }

    // MARK: - Key Management

    private func loadOrGenerateKey() {
        if let keyData = KeychainHelper.shared.load(key: .privateKey) {
            do {
                privateKey = try Curve25519.Signing.PrivateKey(rawRepresentation: keyData)
            } catch {
                print("[DeviceIdentity] Failed to load key: \(error)")
                generateNewKey()
            }
        } else {
            generateNewKey()
        }
    }

    private func generateNewKey() {
        privateKey = Curve25519.Signing.PrivateKey()
        if let key = privateKey {
            do {
                try KeychainHelper.shared.save(key.rawRepresentation, for: .privateKey)
            } catch {
                print("[DeviceIdentity] Failed to save key: \(error)")
            }
        }
    }

    // MARK: - Public Interface

    /// The device's public key in Base64 format
    var publicKeyBase64: String {
        guard let key = privateKey else { return "" }
        return key.publicKey.rawRepresentation.base64EncodedString()
    }

    /// Device ID derived from public key fingerprint (first 16 bytes of SHA256)
    var deviceId: String {
        guard let key = privateKey else { return "unknown" }
        let hash = SHA256.hash(data: key.publicKey.rawRepresentation)
        let bytes = Array(hash.prefix(16))
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    /// Sign a nonce string and return the signature in Base64
    func sign(nonce: String) throws -> String {
        guard let key = privateKey else {
            throw DeviceIdentityError.noPrivateKey
        }

        guard let nonceData = nonce.data(using: .utf8) else {
            throw DeviceIdentityError.invalidNonce
        }

        let signature = try key.signature(for: nonceData)
        return signature.base64EncodedString()
    }

    /// Create DeviceInfo for connect request
    func createDeviceInfo(nonce: String, timestamp: Int64) throws -> DeviceInfo {
        let signature = try sign(nonce: nonce)
        return DeviceInfo(
            id: deviceId,
            publicKey: publicKeyBase64,
            signature: signature,
            signedAt: timestamp,
            nonce: nonce
        )
    }

    /// Reset device identity (generates new keypair)
    func reset() {
        KeychainHelper.shared.delete(key: .privateKey)
        generateNewKey()
    }
}

// MARK: - Errors

enum DeviceIdentityError: Error, LocalizedError {
    case noPrivateKey
    case invalidNonce
    case signatureFailed

    var errorDescription: String? {
        switch self {
        case .noPrivateKey:
            return "No private key available"
        case .invalidNonce:
            return "Invalid nonce data"
        case .signatureFailed:
            return "Failed to create signature"
        }
    }
}
