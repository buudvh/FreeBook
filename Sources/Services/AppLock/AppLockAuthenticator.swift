import Foundation
import LocalAuthentication

/// Hỏi Face ID / Touch ID, không nhận thì hệ thống tự chuyển sang mật mã máy (`.deviceOwnerAuthentication`).
///
/// App chạy trong LiveContainer thì quyền Face ID là của app chứa; không có quyền thì iOS hỏi thẳng mật mã, vẫn mở được.
@MainActor
final class AppLockAuthenticator {
    enum Outcome: Equatable {
        case success
        /// Người dùng huỷ hoặc nhập sai.
        case denied
        /// Máy không đặt mật mã: không có gì để hỏi.
        case unavailable
    }

    static let shared = AppLockAuthenticator()

    /// Hộp Face ID đang hiện (nó làm app `inactive`, đừng coi là rời app).
    private(set) var isAuthenticating = false

    private init() {}

    func authenticate(reason: String) async -> Outcome {
        guard !isAuthenticating else { return .denied }
        let context = LAContext()
        var policyError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &policyError) else {
            let code = policyError?.code ?? 0
            AppLogger.shared.log("❌ [AppLock] Không hỏi được Face ID / mật mã: mã lỗi \(code)")
            return code == LAError.Code.passcodeNotSet.rawValue ? .unavailable : .denied
        }
        isAuthenticating = true
        defer { isAuthenticating = false }
        do {
            let passed = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
            return passed ? .success : .denied
        } catch {
            AppLogger.shared.log("🔒 [AppLock] Chưa xác thực: mã \((error as NSError).code)")
            return .denied
        }
    }
}
