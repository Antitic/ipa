import SwiftUI

struct ConnectView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        ZStack {
            Backdrop()
            VStack(spacing: 28) {
                Spacer()
                Image(systemName: "paperclip")
                    .font(.system(size: 54, weight: .bold))
                    .foregroundStyle(Color.ink)
                    .frame(width: 112, height: 112)
                    .glass(36, tint: Color.clip)
                VStack(spacing: 8) {
                    Text("Paperclip").font(.system(size: 40, weight: .bold, design: .rounded))
                    Text("Ta société d'agents, dans ta poche.")
                        .font(.system(.body, design: .rounded)).foregroundStyle(.white.opacity(0.7))
                }
                VStack(spacing: 14) {
                    TextField("https://paperclip.exemple.xyz", text: $store.baseURL)
                        .textFieldStyle(.plain)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .font(.system(.body, design: .monospaced))
                        .padding(.horizontal, 18).padding(.vertical, 15)
                        .glass(24)
                    Button {
                        Task { await store.connect() }
                    } label: {
                        HStack {
                            if store.connecting { ProgressView().tint(Color.ink) }
                            Text(store.waitingApproval ? "En attente de ton accord…" : "Se connecter")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(GlassButtonStyle(prominent: true))
                    .disabled(store.connecting)

                    if let u = store.approvalURL {
                        Link(destination: u) {
                            Text("Ouvrir la page d'autorisation").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(GlassButtonStyle())
                    }
                    if store.waitingApproval {
                        Text("Autorise « Paperclip pour iPhone » dans la page d'autorisation (connecte-toi à Paperclip si besoin), puis reviens ici.")
                            .font(.footnote).multilineTextAlignment(.center).foregroundStyle(.white.opacity(0.7))
                    }
                    if let e = store.connectError {
                        Text(e).font(.footnote).foregroundStyle(Color.bad).multilineTextAlignment(.center)
                    }
                    Button("Essayer la démo") { store.startDemo() }
                        .buttonStyle(GlassButtonStyle())
                }
                .padding(.horizontal, 24)
                Spacer()
            }
        }
    }
}
