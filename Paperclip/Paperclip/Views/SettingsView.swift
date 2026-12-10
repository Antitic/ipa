import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var updater: Updater

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    HStack {
                        Text("Réglages").font(.system(size: 34, weight: .bold, design: .rounded))
                        Spacer()
                    }
                    .padding(.top, 8)
                    server
                    update
                    account
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
            .scrollIndicators(.hidden)
            .background(Backdrop())
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var server: some View {
        HStack(spacing: 12) {
            Circle().fill(store.error == nil ? Color.ok : Color.warn).frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text("Serveur").font(.caption).foregroundStyle(.white.opacity(0.6))
                Text(store.demo ? "mode démo" : store.baseURL.replacingOccurrences(of: "https://", with: ""))
                    .font(.system(.subheadline, design: .monospaced)).lineLimit(1)
            }
            Spacer()
            Text(store.demo ? "démo" : (store.error == nil ? "connecté" : "problème"))
                .font(.system(.caption, design: .monospaced)).foregroundStyle(store.error == nil ? Color.ok : Color.warn)
        }
        .padding(16)
        .glass(24)
    }

    private var update: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                SectionLabel(text: "Mises à jour")
                Spacer()
                Text("v\(updater.currentVersion) · build \(updater.currentBuild)")
                    .font(.system(.caption, design: .monospaced)).foregroundStyle(.white.opacity(0.7))
            }

            if updater.available, let m = updater.manifest {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Version \(m.version) disponible").font(.system(.headline, design: .rounded, weight: .bold))
                        Spacer()
                        Image(systemName: "arrow.down.circle.fill").foregroundStyle(Color.clip).font(.title3)
                    }
                    if let n = m.notes { Text(n).font(.footnote).foregroundStyle(.white.opacity(0.75)) }
                    Button("Installer avec \(updater.installer.label)") { updater.install() }
                        .buttonStyle(GlassButtonStyle(prominent: true))
                        .frame(maxWidth: .infinity)
                }
                .padding(14)
                .glass(22, tint: Color.clip.opacity(0.22))
            } else {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(Color.ok)
                    Text(updater.error ?? "Tu as la dernière version.").font(.subheadline)
                }
            }

            Toggle("Mise à jour automatique", isOn: $updater.auto).tint(.clip)

            HStack {
                Text("Installer avec").font(.subheadline)
                Spacer()
                Picker("", selection: $updater.installer) {
                    ForEach(InstallerKind.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.menu)
            }

            Button {
                Task { await updater.check() }
            } label: {
                HStack {
                    if updater.checking { ProgressView().tint(.white) }
                    Text(updater.checking ? "Vérification…" : "Vérifier maintenant")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(GlassButtonStyle())

            if let d = updater.lastCheck {
                Text("dernière vérification : \(d.formatted(.relative(presentation: .named)))")
                    .font(.system(.caption2, design: .monospaced)).foregroundStyle(.white.opacity(0.5))
            }
        }
        .padding(18)
        .glass(28)
    }

    private var account: some View {
        VStack(spacing: 14) {
            Button(role: .destructive) {
                store.disconnect()
            } label: {
                Text(store.demo ? "Quitter la démo" : "Se déconnecter").frame(maxWidth: .infinity)
            }
            .buttonStyle(GlassButtonStyle())
        }
    }
}
