import SwiftUI
import UIKit

/// Mise à jour via le serveur : l'appli lit un petit `update.json`, compare le numéro de build
/// et, si une version plus récente existe, passe l'IPA à l'outil d'installation (LiveContainer,
/// SideStore ou AltStore) par son lien `…://install?url=`.
struct UpdateManifest: Codable, Equatable {
    var version: String
    var build: Int
    var ipa: String
    var notes: String?
    var date: String?
}

enum InstallerKind: String, CaseIterable, Identifiable {
    case livecontainer, sidestore, altstore
    var id: String { rawValue }
    var label: String {
        switch self {
        case .livecontainer: return "LiveContainer"
        case .sidestore: return "SideStore"
        case .altstore: return "AltStore"
        }
    }
    var scheme: String { rawValue }
}

@MainActor
final class Updater: ObservableObject {
    @Published var manifest: UpdateManifest?
    @Published var checking = false
    @Published var lastCheck: Date?
    @Published var error: String?

    @Published var manifestURL: String {
        didSet { UserDefaults.standard.set(manifestURL, forKey: "manifestURL") }
    }
    @Published var auto: Bool {
        didSet { UserDefaults.standard.set(auto, forKey: "autoUpdate") }
    }
    @Published var installer: InstallerKind {
        didSet { UserDefaults.standard.set(installer.rawValue, forKey: "installer") }
    }

    init() {
        let d = UserDefaults.standard
        manifestURL = d.string(forKey: "manifestURL") ?? "https://apps.dipherant.xyz/paperclip/update.json"
        auto = d.object(forKey: "autoUpdate") as? Bool ?? true
        installer = InstallerKind(rawValue: d.string(forKey: "installer") ?? "") ?? .livecontainer
        if ProcessInfo.processInfo.arguments.contains("-demo") {
            manifest = UpdateManifest(version: "1.1.0", build: 2, ipa: "https://apps.dipherant.xyz/paperclip/Paperclip.ipa",
                                      notes: "Nouveau fil de discussion, approbations plus rapides.", date: nil)
            lastCheck = Date().addingTimeInterval(-120)
        }
    }

    var currentVersion: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?" }
    var currentBuild: Int { Int(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") ?? 0 }
    var available: Bool { (manifest?.build ?? 0) > currentBuild }

    func check(auto isAuto: Bool = false) async {
        if isAuto && !auto { return }
        if ProcessInfo.processInfo.arguments.contains("-demo") { return }
        guard let url = URL(string: manifestURL) else { return }
        checking = true
        defer { checking = false }
        do {
            var req = URLRequest(url: url)
            req.cachePolicy = .reloadIgnoringLocalCacheData
            req.timeoutInterval = 15
            let (data, resp) = try await URLSession.shared.data(for: req)
            if let h = resp as? HTTPURLResponse, h.statusCode != 200 { throw APIError.http(h.statusCode, "") }
            manifest = try JSONDecoder().decode(UpdateManifest.self, from: data)
            lastCheck = Date()
            error = nil
        } catch {
            self.error = "Serveur de mises à jour injoignable."
        }
    }

    func install() {
        guard let m = manifest,
              let enc = m.ipa.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")),
              let url = URL(string: "\(installer.scheme)://install?url=\(enc)") else { return }
        UIApplication.shared.open(url)
    }
}
