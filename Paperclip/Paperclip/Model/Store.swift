import SwiftUI
import UIKit

@MainActor
final class Store: ObservableObject {
    @Published var baseURL: String
    @Published var email: String
    @Published var connected = false
    @Published var demo = false
    @Published var companies: [Company] = []
    @Published var company: Company?
    @Published var agents: [Agent] = []
    @Published var issues: [Issue] = []
    @Published var chats: [Issue] = []
    @Published var approvals: [Approval] = []
    @Published var dashboard: Dashboard?
    @Published var loading = false
    @Published var error: String?
    @Published var connecting = false
    @Published var waitingApproval = false
    @Published var connectError: String?
    @Published var approvalURL: URL?

    var api: APIClient?

    var pendingApprovals: [Approval] { approvals.filter { ($0.status ?? "pending") == "pending" || $0.status == "revision_requested" } }
    var openIssues: [Issue] { issues.filter { !["done", "cancelled"].contains($0.status ?? "") } }

    init() {
        let d = UserDefaults.standard
        baseURL = d.string(forKey: "baseURL") ?? "https://paperclip.dipherant.xyz"
        email = d.string(forKey: "email") ?? ""
        if ProcessInfo.processInfo.arguments.contains("-demo") {
            startDemo()
        } else if let t = Keychain.get("boardToken") {
            api = APIClient(baseURL: baseURL, token: t)
            connected = true
        }
    }

    func start() async {
        if demo { return }
        if connected { await refresh() }
    }

    // MARK: Données

    func refresh() async {
        if demo { return }
        guard let api else { return }
        loading = true
        defer { loading = false }
        do {
            let list: [Company] = try await api.list("/companies")
            companies = list
            let saved = UserDefaults.standard.string(forKey: "companyId")
            guard let c = list.first(where: { $0.id == (company?.id ?? saved) }) ?? list.first else {
                error = "Aucune société sur ce compte."
                return
            }
            company = c
            let cid = c.id
            async let a: [Agent] = api.list("/companies/\(cid)/agents")
            async let i: [Issue] = api.list("/companies/\(cid)/issues", query: [URLQueryItem(name: "limit", value: "200")])
            async let p: [Approval] = api.list("/companies/\(cid)/approvals", query: [URLQueryItem(name: "status", value: "pending")])
            async let ch: [Issue] = api.list("/companies/\(cid)/chats")
            async let d: Dashboard? = try? api.get("/companies/\(cid)/dashboard")
            agents = try await a
            issues = ((try? await i) ?? issues).filter { !$0.isChat }
            approvals = (try? await p) ?? approvals
            chats = (try? await ch) ?? chats
            dashboard = await d
            error = nil
        } catch {
            if case APIError.http(let code, _) = error, code == 401 {
                self.error = "Session expirée, reconnecte-toi."
                disconnect()
            } else {
                self.error = error.localizedDescription
            }
        }
    }

    func selectCompany(_ c: Company) async {
        company = c
        UserDefaults.standard.set(c.id, forKey: "companyId")
        await refresh()
    }

    func decide(_ a: Approval, approve: Bool) async {
        approvals.removeAll { $0.id == a.id }
        if demo { return }
        do {
            _ = try await api?.raw("/approvals/\(a.id)/\(approve ? "approve" : "reject")", method: "POST", body: [:])
        } catch { self.error = error.localizedDescription }
        await refresh()
    }

    func setPaused(_ agent: Agent, _ paused: Bool) async {
        if let i = agents.firstIndex(of: agent) { agents[i].status = paused ? "paused" : "idle" }
        if demo { return }
        do {
            _ = try await api?.raw("/agents/\(agent.id)/\(paused ? "pause" : "resume")", method: "POST", body: [:])
        } catch { self.error = error.localizedDescription }
        await refresh()
    }

    func createIssue(title: String, description: String, agent: Agent?) async -> Bool {
        if demo {
            issues.insert(Issue(id: UUID().uuidString, identifier: "PAP-\(20 + issues.count)", title: title, status: "todo",
                                priority: nil, assigneeAgentId: agent?.id, description: description), at: 0)
            return true
        }
        guard let api, let cid = company?.id else { return false }
        var body: [String: Any] = ["title": title, "status": "todo"]
        if !description.isEmpty { body["description"] = description }
        if let agent { body["assigneeAgentId"] = agent.id }
        do {
            _ = try await api.raw("/companies/\(cid)/issues", method: "POST", body: body)
            await refresh()
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    func agent(_ id: String?) -> Agent? { agents.first { $0.id == id } }
    func chat(for agent: Agent) -> Issue? { chats.first { $0.conversationAgentId == agent.id } }

    // MARK: Connexion

    /// Connexion native : e-mail + mot de passe → session → jeton « board » approuvé automatiquement.
    func login(password: String) async {
        let url = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let mail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard URL(string: url)?.host != nil else { connectError = "Adresse du serveur invalide."; return }
        guard !mail.isEmpty, !password.isEmpty else { connectError = "Renseigne ton e-mail et ton mot de passe."; return }
        UserDefaults.standard.set(url, forKey: "baseURL")
        UserDefaults.standard.set(mail, forKey: "email")
        connecting = true
        connectError = nil
        defer { connecting = false; clearCookies(url) }
        let client = APIClient(baseURL: url, token: nil)
        do {
            do {
                _ = try await client.raw("/auth/sign-in/email", method: "POST",
                                         body: ["email": mail, "password": password, "rememberMe": false])
            } catch APIError.http(let code, let msg) where code == 401 || code == 400 || code == 403 {
                throw APIError.message(code == 401 ? "E-mail ou mot de passe incorrect." : msg)
            }
            let (id, secret, boardToken) = try await createChallenge(client)
            let d = try await client.raw("/cli-auth/challenges/\(id)/approve", method: "POST", body: ["token": secret])
            let ok = ((try? JSONSerialization.jsonObject(with: d) as? [String: Any])?["approved"] as? Bool) ?? true
            guard ok else { throw APIError.message("Le serveur a refusé l'autorisation.") }
            _ = try? await client.raw("/auth/sign-out", method: "POST", body: [:])
            finish(url: url, token: boardToken)
            await refresh()
        } catch {
            connectError = error.localizedDescription
        }
    }

    /// Repli : autorisation depuis Safari (comme la CLI Paperclip).
    func loginWithBrowser() async {
        let url = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard URL(string: url)?.host != nil else { connectError = "Adresse du serveur invalide."; return }
        UserDefaults.standard.set(url, forKey: "baseURL")
        connecting = true
        connectError = nil
        defer { connecting = false; waitingApproval = false; approvalURL = nil }
        let client = APIClient(baseURL: url, token: nil)
        do {
            let (id, secret, boardToken, approval) = try await createChallengeWithURL(client)
            waitingApproval = true
            if let u = approval {
                approvalURL = u
                _ = await UIApplication.shared.open(u)
            }
            for _ in 0..<300 {
                try await Task.sleep(nanoseconds: 2_000_000_000)
                guard let d = try? await client.raw("/cli-auth/challenges/\(id)", query: [URLQueryItem(name: "token", value: secret)]),
                      let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                      let st = o["status"] as? String else { continue }
                if st == "approved" {
                    finish(url: url, token: boardToken)
                    await refresh()
                    return
                }
                if st == "cancelled" || st == "expired" { throw APIError.message("Autorisation \(st == "expired" ? "expirée" : "annulée").") }
            }
            throw APIError.message("Autorisation trop longue, réessaie.")
        } catch is CancellationError {
        } catch {
            connectError = error.localizedDescription
        }
    }

    private func createChallenge(_ client: APIClient) async throws -> (String, String, String) {
        let r = try await createChallengeWithURL(client)
        return (r.0, r.1, r.2)
    }

    private func createChallengeWithURL(_ client: APIClient) async throws -> (String, String, String, URL?) {
        let data = try await client.raw("/cli-auth/challenges", method: "POST",
                                        body: ["command": "paperclip-ios", "clientName": "Paperclip pour iPhone"])
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let id = obj["id"] as? String,
              let secret = obj["token"] as? String,
              let boardToken = obj["boardApiToken"] as? String else {
            throw APIError.message("Réponse inattendue du serveur.")
        }
        var approval = obj["approvalUrl"] as? String
        if approval == nil, let p = obj["approvalPath"] as? String { approval = client.baseURL + p }
        return (id, secret, boardToken, approval.flatMap(URL.init(string:)))
    }

    private func finish(url: String, token: String) {
        Keychain.set(token, for: "boardToken")
        api = APIClient(baseURL: url, token: token)
        connected = true
        error = nil
    }

    private func clearCookies(_ url: String) {
        guard let host = URL(string: url)?.host else { return }
        let jar = HTTPCookieStorage.shared
        jar.cookies?.filter { host.hasSuffix($0.domain.trimmingCharacters(in: CharacterSet(charactersIn: "."))) }.forEach(jar.deleteCookie)
    }

    func disconnect() {
        Keychain.delete("boardToken")
        api = nil
        connected = false
        demo = false
        companies = []
        company = nil
        agents = []
        issues = []
        chats = []
        approvals = []
        dashboard = nil
    }

    func startDemo() {
        demo = true
        company = Demo.company
        companies = [Demo.company]
        agents = Demo.agents
        issues = Demo.issues
        approvals = Demo.approvals
        dashboard = Demo.dashboard
    }
}

// MARK: - Chat avec un agent (conversation native Paperclip : /companies/:id/chats/:agent)

@MainActor
final class ChatModel: ObservableObject {
    @Published var messages: [ChatMessage] = []
    @Published var typing = false
    @Published var error: String?
    let agent: Agent
    private var issueId: String?
    private var seeded = false

    init(agent: Agent) { self.agent = agent }

    func reload(_ store: Store) async {
        if store.demo {
            if !seeded { seeded = true; messages = Demo.chat(for: agent) }
            return
        }
        guard let api = store.api, let cid = store.company?.id else { return }
        if issueId == nil {
            if let c = store.chat(for: agent) {
                issueId = c.id
            } else if let d = try? await api.raw("/companies/\(cid)/chats/\(agent.id)"),
                      let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
                issueId = o["id"] as? String
            }
        }
        guard let id = issueId else { return }
        do {
            let cs: [Comment] = try await api.list("/issues/\(id)/comments")
            let server = cs.sorted { ($0.createdAt ?? "") < ($1.createdAt ?? "") }.map {
                ChatMessage(id: $0.id, text: $0.body ?? "", mine: $0.fromUser, date: $0.createdAt)
            }
            // Garde les messages encore en vol qui ne sont pas revenus du serveur.
            let pending = messages.filter { m in m.pending && !server.contains { $0.mine && $0.text == m.text } }
            if let last = server.last, !last.mine { typing = false }
            messages = server + pending
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    func send(_ text: String, _ store: Store) async {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        let local = ChatMessage(id: UUID().uuidString, text: t, mine: true, pending: true)
        messages.append(local)
        if store.demo {
            messages[messages.count - 1].pending = false
            typing = true
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            typing = false
            messages.append(Demo.reply(to: t, agent: agent))
            return
        }
        guard let api = store.api, let cid = store.company?.id else { return }
        do {
            if issueId == nil {
                let d = try await api.raw("/companies/\(cid)/chats/\(agent.id)", method: "POST", body: [:])
                issueId = (try? JSONSerialization.jsonObject(with: d) as? [String: Any])?["id"] as? String
            }
            guard let id = issueId else { throw APIError.message("Impossible d'ouvrir la conversation.") }
            _ = try await api.raw("/issues/\(id)/comments", method: "POST",
                                  body: ["body": t, "clientRequestId": UUID().uuidString.lowercased()])
            typing = true
        } catch {
            messages.removeAll { $0.id == local.id }
            self.error = error.localizedDescription
        }
        await reload(store)
    }
}
