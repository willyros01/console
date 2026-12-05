// Backend.swift — sign-in (The Scorecard's own accounts) and the helper's figures.
//
// The app holds no secrets: the Scorecard web key below is public (it is in
// every copy of The Scorecard). All figures are worked out by The Marker's
// helper on Cloudflare, which answers only the app owner (App Design Guideline).
import Foundation
import Security

enum Config {
    static let helper = "https://marker.willyros01.workers.dev"
    static let scorecardKey = "AIzaSyA5qWtnz3QHco5YSAlHb7TXmCNg1kUdVhA"
    static var version: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(v) (\(b))"
    }
}

/// Problems, in plain words for the screen.
enum ConsoleError: LocalizedError {
    case message(String)
    case signedOut
    case notOwner
    case noUsageAccess
    case cancelled

    var errorDescription: String? {
        switch self {
        case .message(let m): return m
        case .signedOut: return "Please sign in again."
        case .notOwner: return "This account is not the app owner. Sign in with your Scorecard owner email."
        case .noUsageAccess: return "Google usage can't be read yet. Run cmv.txt in Cloud Shell once."
        case .cancelled: return "Stopped before it finished. Pull down to try again."
        }
    }
}

/// The sign-in kept on this device (Keychain). A save counts only once it reads back.
enum Keychain {
    private static let service = "io.github.willyros01.console"

    private static func query(_ key: String) -> [String: Any] {
        {
            var q: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccount as String: key]
            #if targetEnvironment(macCatalyst)
            // Mac edition (1.1.9): the Mac's own keychain, which needs no extra signing permission.
            q[kSecUseDataProtectionKeychain as String] = false
            #endif
            return q
        }()
    }

    static func save(_ value: String, for key: String) -> Bool {
        SecItemDelete(query(key) as CFDictionary)
        var add = query(key)
        add[kSecValueData as String] = Data(value.utf8)
        #if !targetEnvironment(macCatalyst)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        #endif
        guard SecItemAdd(add as CFDictionary, nil) == errSecSuccess else { return false }
        return read(key) == value
    }

    static func read(_ key: String) -> String? {
        var q = query(key)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func delete(_ key: String) {
        SecItemDelete(query(key) as CFDictionary)
    }
}

/// Network access. In the simulator tests (Debug builds only) answers come from MockServer.
enum Net {
    static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 30
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uitest-mock") {
            c.protocolClasses = [MockServer.self]
        }
        #endif
        return URLSession(configuration: c)
    }()

    static func send(_ req: URLRequest) async throws -> (Data, Int) {
        do {
            let (data, res) = try await session.data(for: req)
            return (data, (res as? HTTPURLResponse)?.statusCode ?? 0)
        } catch {
            // A request stopped by the app itself (not the network) is not a connection problem.
            if error is CancellationError || (error as? URLError)?.code == .cancelled { throw ConsoleError.cancelled }
            throw ConsoleError.message("No connection. Check the internet and pull down to try again.")
        }
    }
}

@MainActor
final class Session: ObservableObject {
    @Published private(set) var signedIn: Bool
    @Published var notice: String = ""

    private var idToken: String?
    private var idTokenUntil = Date.distantPast
    private static let refreshKey = "refresh"

    init() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uitest-reset") { Keychain.delete(Session.refreshKey); UserDefaults.standard.removeObject(forKey: TextSize.key); UserDefaults.standard.removeObject(forKey: LauncherRow.hiddenKey) }
        #endif
        signedIn = Keychain.read(Session.refreshKey) != nil
    }

    func signIn(email: String, password: String) async throws {
        let e = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !e.isEmpty, !password.isEmpty else { throw ConsoleError.message("Type your email and password.") }
        var req = URLRequest(url: URL(string: "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=\(Config.scorecardKey)")!)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: ["email": e, "password": password, "returnSecureToken": true])
        let (data, status) = try await Net.send(req)
        let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard status == 200, let id = obj["idToken"] as? String, let refresh = obj["refreshToken"] as? String else {
            let code = ((obj["error"] as? [String: Any])?["message"] as? String) ?? ""
            if code.hasPrefix("INVALID") || code.hasPrefix("EMAIL_NOT_FOUND") || code.hasPrefix("INVALID_PASSWORD") {
                throw ConsoleError.message("Wrong email or password.")
            }
            if code.hasPrefix("TOO_MANY_ATTEMPTS") { throw ConsoleError.message("Too many tries. Wait a few minutes, then try again.") }
            throw ConsoleError.message("Sign-in failed (\(code.isEmpty ? String(status) : code)). Please try again.")
        }
        guard Keychain.save(refresh, for: Session.refreshKey) else {
            throw ConsoleError.message("The sign-in could not be saved on this device. Please try again.")
        }
        idToken = id
        idTokenUntil = Date().addingTimeInterval(TimeInterval(Int(obj["expiresIn"] as? String ?? "3600") ?? 3600) - 300)
        notice = ""
        signedIn = true
    }

    func signOut(_ why: String = "") {
        Keychain.delete(Session.refreshKey)
        idToken = nil
        idTokenUntil = .distantPast
        notice = why
        signedIn = false
    }

    /// A fresh sign-in pass for the helper.
    func token() async throws -> String {
        if let t = idToken, Date() < idTokenUntil { return t }
        guard let refresh = Keychain.read(Session.refreshKey) else { signOut(); throw ConsoleError.signedOut }
        var req = URLRequest(url: URL(string: "https://securetoken.googleapis.com/v1/token?key=\(Config.scorecardKey)")!)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let enc = refresh.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? refresh
        req.httpBody = Data("grant_type=refresh_token&refresh_token=\(enc)".utf8)
        let (data, status) = try await Net.send(req)
        let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard status == 200, let id = obj["id_token"] as? String else {
            if status == 400 { signOut("Your sign-in has ended. Please sign in again."); throw ConsoleError.signedOut }
            throw ConsoleError.message("Could not renew the sign-in (\(status)). Pull down to try again.")
        }
        if let newRefresh = obj["refresh_token"] as? String, newRefresh != refresh {
            _ = Keychain.save(newRefresh, for: Session.refreshKey)
        }
        idToken = id
        idTokenUntil = Date().addingTimeInterval(TimeInterval(Int(obj["expires_in"] as? String ?? "3600") ?? 3600) - 300)
        return id
    }

    /// One of the helper's console figures.
    func fetch<T: Decodable>(_ path: String, body: [String: Any] = [:], as type: T.Type) async throws -> T {
        let t = try await token()
        var req = URLRequest(url: URL(string: Config.helper + path)!)
        req.httpMethod = "POST"
        req.setValue("Bearer \(t)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, status) = try await Net.send(req)
        let err = ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any])?["error"] as? String
        if status == 401 { idToken = nil; throw ConsoleError.message("The helper did not accept the sign-in. Pull down to try again.") }
        if status == 403 || err == "OWNER_ONLY" { signOut(ConsoleError.notOwner.errorDescription ?? ""); throw ConsoleError.notOwner }
        if err == "NO_USAGE_ACCESS" { throw ConsoleError.noUsageAccess }
        guard status == 200, err == nil else {
            throw ConsoleError.message("The helper could not answer (\(err ?? String(status))). Pull down to try again.")
        }
        do { return try JSONDecoder().decode(T.self, from: data) }
        catch { throw ConsoleError.message("The helper's answer could not be read. Please tell Claude.") }
    }

    /// The same, plus the helper's own one-line note for the card, if it sent one (1.1.5).
    /// The helper writes the text; the app only shows it.
    func fetchNoted<T: Decodable>(_ path: String, body: [String: Any] = [:], as type: T.Type) async throws -> (T, String?) {
        let n = try await fetch(path, body: body, as: Noted<T>.self)
        return (n.value, n.note)
    }
}

/// Reads any answer and its optional "note" line in one go.
struct Noted<T: Decodable>: Decodable {
    let value: T
    let note: String?
    private enum K: String, CodingKey { case note }
    init(from decoder: Decoder) throws {
        value = try T(from: decoder)
        let c = try decoder.container(keyedBy: K.self)
        let n = try c.decodeIfPresent(String.self, forKey: .note)?.trimmingCharacters(in: .whitespacesAndNewlines)
        note = (n?.isEmpty ?? true) ? nil : n
    }
}
