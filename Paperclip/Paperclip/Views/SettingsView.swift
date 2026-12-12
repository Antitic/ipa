import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var updater: Updater

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    group("Instance") {
                        row("Serveur") {
                            Text(store.demo ? "démo" : store.baseURL.replacingOccurrences(of: "https://", with: ""))
                                .font(.mono(12)).foregroundStyle(Color.pcMutedFg).lineLimit(1)
                        }
                        Divider1()
                        row("État") {
                            HStack(spacing: 6) {
                                Circle().fill(store.error == nil ? Color.stDone : Color.stTodo).frame(width: 7, height: 7)
                                Text(store.demo ? "mode démo" : (store.error == nil ? "connecté" : "problème"))
                                    .font(.inter(13)).foregroundStyle(Color.pcMutedFg)
                            }
                        }
                        if !store.email.isEmpty && !store.demo {
                            Divider1()
                            row("Compte") { Text(store.email).font(.inter(13)).foregroundStyle(Color.pcMutedFg).lineLimit(1) }
                        }
                        if store.companies.count > 1 {
                            Divider1()
                            row("Société") { CompanyMenu() }
                        }
                    }

                    group("Mises à jour", trailing: "v\(updater.currentVersion) (\(updater.currentBuild))") {
                        if updater.available, let m = updater.manifest {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 8) {
                                    StatusBadge(text: "Nouveau", color: .ask)
                                    Text("Version \(m.version)").font(.inter(15, .semibold)).foregroundStyle(Color.pcFg)
                                }
                                if let n = m.notes { Text(n).font(.inter(13)).foregroundStyle(Color.pcMutedFg) }
                                Button("Installer avec \(updater.installer.label)") { updater.install() }
                                    .buttonStyle(PCButtonStyle(kind: .primary))
                                    .padding(.top, 2)
                            }
                            .padding(14)
                            Divider1()
                        } else {
                            HStack(spacing: 8) {
                                Image(systemName: updater.error == nil ? "checkmark.circle" : "exclamationmark.circle")
                                    .foregroundStyle(updater.error == nil ? Color.stDone : Color.stTodo)
                                Text(updater.error ?? "Tu as la dernière version.").font(.inter(14)).foregroundStyle(Color.pcFg)
                                Spacer()
                            }
                            .padding(14)
                            Divider1()
                        }
                        Toggle(isOn: $updater.auto) {
                            Text("Vérifier automatiquement").font(.inter(14)).foregroundStyle(Color.pcFg)
                        }
                        .tint(Color.stDone)
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        Divider1()
                        row("Installer avec") {
                            Picker("", selection: $updater.installer) {
                                ForEach(InstallerKind.allCases) { Text($0.label).tag($0) }
                            }
                            .pickerStyle(.menu).tint(Color.pcMutedFg)
                        }
                        Divider1()
                        Button {
                            Task { await updater.check() }
                        } label: {
                            HStack {
                                Text(updater.checking ? "Vérification…" : "Vérifier maintenant").font(.inter(14, .medium)).foregroundStyle(Color.pcFg)
                                Spacer()
                                if updater.checking { ProgressView() }
                                else if let d = updater.lastCheck {
                                    Text(d.formatted(.relative(presentation: .named))).font(.mono(11)).foregroundStyle(Color.pcDim)
                                }
                            }
                            .padding(14)
                            .contentShape(Rectangle())
                        }
                    }

                    Button(store.demo ? "Quitter la démo" : "Se déconnecter") { store.disconnect() }
                        .buttonStyle(PCButtonStyle(kind: .danger))

                    HStack {
                        Spacer()
                        VStack(spacing: 6) {
                            PaperclipLogo(size: 20).opacity(0.5)
                            Text("Paperclip pour iPhone").font(.mono(11)).foregroundStyle(Color.pcDim)
                        }
                        Spacer()
                    }
                    .padding(.top, 10)
                }
                .padding(16)
            }
            .pcScreen()
            .navigationTitle("Réglages")
        }
    }

    private func group<C: View>(_ title: String, trailing: String? = nil, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: title, trailing: trailing)
            VStack(spacing: 0) { content() }
                .background(Color.pcCard, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.pcBorder))
        }
    }

    private func row<C: View>(_ label: String, @ViewBuilder _ value: () -> C) -> some View {
        HStack {
            Text(label).font(.inter(14)).foregroundStyle(Color.pcFg)
            Spacer(minLength: 12)
            value()
        }
        .padding(.horizontal, 14).frame(minHeight: 46)
    }
}
