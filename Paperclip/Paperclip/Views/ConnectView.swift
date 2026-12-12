import SwiftUI

struct ConnectView: View {
    @EnvironmentObject var store: Store
    @State private var password = ""
    @State private var showServer = false
    @State private var browserTask: Task<Void, Never>?
    @FocusState private var focus: Field?
    enum Field { case server, email, password }

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                VStack(spacing: 14) {
                    PaperclipLogo(size: 44)
                        .frame(width: 72, height: 72)
                        .background(Color.pcCard, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.pcBorder))
                    Text("Paperclip").font(.inter(26, .bold)).foregroundStyle(Color.pcFg)
                    Text("Connecte-toi à ton instance pour piloter tes agents.")
                        .font(.inter(14)).foregroundStyle(Color.pcMutedFg).multilineTextAlignment(.center)
                }
                .padding(.top, 70)

                VStack(alignment: .leading, spacing: 14) {
                    if showServer {
                        field("Serveur") {
                            TextField("", text: $store.baseURL, prompt: Text("https://paperclip.exemple.xyz").foregroundColor(.pcDim))
                                .keyboardType(.URL).textContentType(.URL)
                                .textInputAutocapitalization(.never).autocorrectionDisabled()
                                .focused($focus, equals: .server)
                                .pcField()
                        }
                    } else {
                        Button { showServer = true } label: {
                            HStack(spacing: 8) {
                                Circle().fill(Color.stDone).frame(width: 6, height: 6)
                                Text(store.baseURL.replacingOccurrences(of: "https://", with: ""))
                                    .font(.mono(12)).foregroundStyle(Color.pcMutedFg)
                                Spacer()
                                Text("Modifier").font(.inter(12, .medium)).foregroundStyle(Color.pcFg)
                            }
                            .padding(.horizontal, 12).frame(height: 34)
                            .background(Color.pcMuted, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                    field("E-mail") {
                        TextField("", text: $store.email, prompt: Text("toi@exemple.com").foregroundColor(.pcDim))
                            .keyboardType(.emailAddress).textContentType(.username)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .focused($focus, equals: .email)
                            .submitLabel(.next).onSubmit { focus = .password }
                            .pcField()
                    }
                    field("Mot de passe") {
                        SecureField("", text: $password, prompt: Text("••••••••").foregroundColor(.pcDim))
                            .textContentType(.password)
                            .focused($focus, equals: .password)
                            .submitLabel(.go).onSubmit(login)
                            .pcField()
                    }

                    if let e = store.connectError {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.circle").foregroundStyle(Color.stBlocked)
                            Text(e).font(.inter(13)).foregroundStyle(Color.stBlocked)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.stBlocked.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                    }

                    Button(action: login) {
                        HStack(spacing: 8) {
                            if store.connecting && !store.waitingApproval { ProgressView().tint(Color.pcPrimaryFg) }
                            Text(store.connecting && !store.waitingApproval ? "Connexion…" : "Se connecter")
                        }
                    }
                    .buttonStyle(PCButtonStyle(kind: .primary))
                    .disabled(store.connecting)
                    .padding(.top, 4)
                }
                .card(18)

                VStack(spacing: 10) {
                    if store.waitingApproval {
                        VStack(spacing: 10) {
                            HStack(spacing: 8) {
                                ProgressView().tint(Color.pcFg)
                                Text("En attente de ton accord dans le navigateur…").font(.inter(13)).foregroundStyle(Color.pcMutedFg)
                            }
                            if let u = store.approvalURL {
                                Link(destination: u) { Text("Rouvrir la page d'autorisation") }
                                    .buttonStyle(PCButtonStyle(kind: .secondary))
                            }
                            Button("Annuler") { browserTask?.cancel() }
                                .buttonStyle(PCButtonStyle(kind: .ghost))
                        }
                    } else {
                        Button("Autoriser via le navigateur") {
                            browserTask = Task { await store.loginWithBrowser() }
                        }
                        .buttonStyle(PCButtonStyle(kind: .ghost))
                        .disabled(store.connecting)
                    }
                    Button("Essayer la démo") { store.startDemo() }
                        .font(.inter(13, .medium))
                        .foregroundStyle(Color.pcMutedFg)
                        .padding(.top, 6)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.pcBackground.ignoresSafeArea())
    }

    private func login() {
        focus = nil
        Task { await store.login(password: password) }
    }

    private func field<C: View>(_ label: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.inter(13, .medium)).foregroundStyle(Color.pcFg)
            content()
        }
    }
}
