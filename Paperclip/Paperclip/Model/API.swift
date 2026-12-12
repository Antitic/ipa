import Foundation
import Security

enum APIError: LocalizedError {
    case badURL
    case http(Int, String)
    case message(String)

    var errorDescription: String? {
        switch self {
        case .badURL: return "Adresse invalide."
        case .http(let code, let body):
            let short = String(body.prefix(140))
            return "Erreur \(code)" + (short.isEmpty ? "" : " : \(short)")
        case .message(let m): return m
        }
    }
}

/// Client minimal de l'API Paperclip (`/api/...`, jeton « board » en Bearer).
final class APIClient {
    let baseURL: String
    var token: String?

    init(baseURL: String, token: String?) {
        var b = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while b.hasSuffix("/") { b.removeLast() }
        self.baseURL = b
        self.token = token
    }

    func raw(_ path: String, method: String = "GET", body: [String: Any]? = nil, query: [URLQueryItem] = []) async throws -> Data {
        guard var comps = URLComponents(string: baseURL + "/api" + path) else { throw APIError.badURL }
        if !query.isEmpty { comps.queryItems = query }
        guard let url = comps.url else { throw APIError.badURL }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = 20
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        // Le garde CSRF de Paperclip exige une origine de confiance pour les requêtes de session.
        req.setValue(baseURL, forHTTPHeaderField: "Origin")
        req.setValue(baseURL + "/", forHTTPHeaderField: "Referer")
        if let token { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let body {
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let h = resp as? HTTPURLResponse, !(200..<300).contains(h.statusCode) {
            var msg = String(data: data, encoding: .utf8) ?? ""
            if let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let m = (o["message"] as? String) ?? (o["error"] as? String) { msg = m }
            throw APIError.http(h.statusCode, msg)
        }
        return data
    }

    /// Envoi d'un fichier en multipart (champ « file »).
    func upload(_ path: String, file: Data, name: String, mime: String) async throws -> Data {
        guard let url = URL(string: baseURL + "/api" + path) else { throw APIError.badURL }
        let boundary = "pc-\(UUID().uuidString)"
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 120
        req.setValue(baseURL, forHTTPHeaderField: "Origin")
        req.setValue(baseURL + "/", forHTTPHeaderField: "Referer")
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        if let token { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        let safe = name.replacingOccurrences(of: "\"", with: "'").replacingOccurrences(of: "\n", with: " ")
        var body = Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"\(safe)\"\r\nContent-Type: \(mime)\r\n\r\n".utf8)
        body.append(file)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        let (data, resp) = try await URLSession.shared.upload(for: req, from: body)
        if let h = resp as? HTTPURLResponse, !(200..<300).contains(h.statusCode) {
            throw APIError.http(h.statusCode, String(data: data, encoding: .utf8) ?? "")
        }
        return data
    }

    func get<T: Decodable>(_ path: String, query: [URLQueryItem] = []) async throws -> T {
        let data = try await raw(path, query: query)
        return try JSONDecoder().decode(T.self, from: data)
    }

    /// Liste : accepte un tableau nu ou un objet qui contient un tableau.
    func list<T: Decodable>(_ path: String, query: [URLQueryItem] = []) async throws -> [T] {
        let data = try await raw(path, query: query)
        if let arr = try? JSONDecoder().decode([T].self, from: data) { return arr }
        if let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
            for v in obj.values {
                if let a = v as? [Any], JSONSerialization.isValidJSONObject(a),
                   let d = try? JSONSerialization.data(withJSONObject: a),
                   let arr = try? JSONDecoder().decode([T].self, from: d) { return arr }
            }
        }
        return []
    }
}

enum Keychain {
    static func set(_ value: String, for key: String) {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: key]
        SecItemDelete(q as CFDictionary)
        var add = q
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }

    static func get(_ key: String) -> String? {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                kSecAttrAccount as String: key,
                                kSecReturnData as String: true,
                                kSecMatchLimit as String: kSecMatchLimitOne]
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }

    static func delete(_ key: String) {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: key]
        SecItemDelete(q as CFDictionary)
    }
}
