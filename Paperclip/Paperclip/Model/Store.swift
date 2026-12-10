import SwiftUI
import UIKit

@MainActor
final class Store: ObservableObject {
    @Published var baseURL: String
    @Published var connected = false
    @Published var demo = false
    @Published var company: Company?
    @Published var agents: [Agent] = []
    @Published var issues: [Issue] = []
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

    init() {
        baseURL = UserDefaults.standard.string(forKey: "baseURL") ?? "https://paperclip.dipherant.xyz"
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
            let companies: [Company] = try await api.list("/companies")
            guard let c = companies.first(where: { $0.id == company?.id }) ?? companies.first else {
                error = "Aucune société trouvée."
                return
            }
            company = c
            let cid = c.id
            async let a: [Agent] = api.list("/companies/\(cid)/agents")
            async let i: [Issue] = api.list("/companies/\(cid)/issues")
            async let p: [Approval] = api.list("/companies/\(cid)/approvals", query: [URLQueryItem(name: "status", value: "pending")])
            async let d: Dashboard? = try? api.get("/companies/\(cid)/dashboard")
            agents = (try? await a) ?? agents
            issues = (try? await i) ?? issues
            approvals = (try? await p) ?? approvals
            dashboard = await d
            error = nil
        } catch {
            if case APIError.http(let code, _) = error, code == 401 || code == 403 {
                self.error = "Session expirée : reconnecte-toi dans Réglages."
            } else {
                self.error = error.localizedDescription
            }
        }
    }

    func decide(_ a: Approval, approve: Bool) async {
        approvals.removeAll { $0.id == a.id }
        if demo { return }
        _ = try? await api?.raw("/approvals/\(a.id)/\(approve ? "approve" : "reject")", method: "POST", body: [:])
        await refresh()
    }

    func createIssue(title: String, agent: Agent?) async {
        if demo {
            issues.insert(Issue(id: UUID().uuidString, identifier: "PAP-\(20 + issues.count)", title: title, status: "todo", priority: nil, assigneeAgentId: agent?.id, description: nil), at: 0)
            return
        }
        guard let api, let cid = company?.id else { return }
        var body: [String: Any] = ["title": title, "status": "todo"]
        if let agent { body["assigneeAgentId"] = agent.id }
        _ = try? await api.raw("/companies/\(cid)/issues", method: "POST", body: body)
        await refresh()
    }

    func agent(_ id: String?) -> Agent? { agents.first { $0.id == id } }

    // MARK: Connexion (autorisation depuis le navigateur, comme la CLI Paperclip)

    func connect() async {
        let url = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard URL(string: url) != nil else { connectError = "Adresse invalide."; return }
        UserDefaults.standard.set(url, forKey: "baseURL")
        connecting = true
        connectError = nil
        defer { connecting = false; waitingApproval = false; approvalURL = nil }
        let client = APIClient(baseURL: url, token: nil)
        do {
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
            waitingApproval = true
            if let a = approval, let u = URL(string: a) {
                approvalURL = u
                _ = await UIApplication.shared.open(u)
            }
            for _ in 0..<180 {
                try await Task.sleep(nanoseconds: 2_000_000_000)
                // Réseau coupé pendant que l'app est en arrière-plan : on réessaie sans planter.
                guard let d = try? await client.raw("/cli-auth/challenges/\(id)", query: [URLQueryItem(name: "token", value: secret)]) else { continue }
                if let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let st = o["status"] as? String {
                    if st == "approved" {
                        Keychain.set(boardToken, for: "boardToken")
                        api = APIClient(baseURL: url, token: boardToken)
                        connected = true
                        await refresh()
                        return
                    }
                    if st == "cancelled" || st == "expired" { throw APIError.message("Autorisation \(st == "expired" ? "expirée" : "annulée").") }
                }
            }
            throw APIError.message("Autorisation trop longue, réessaie.")
        } catch {
            connectError = error.localizedDescription
        }
    }

    func disconnect() {
        Keychain.delete("boardToken")
        api = nil
        connected = false
        demo = false
        company = nil
        agents = []
        issues = []
        approvals = []
        dashboard = nil
    }

    func startDemo() {
        demo = true
        company = Demo.company
        agents = Demo.agents
        issues = Demo.issues
        approvals = Demo.approvals
        dashboard = Demo.dashboard
    }
}

// MARK: - Discussion avec un agent (fil de commentaires d'une tâche)

@MainActor
final class ChatModel: ObservableObject {
    @Published var messages: [ChatMessage] = []
    @Published var typing = false
    let agent: Agent
    private var issueId: String?
    private var seeded = false

    init(agent: Agent) { self.agent = agent }

    var threadTitle: String { "Discussion avec \(agent.name)" }

    func reload(_ store: Store) async {
        if store.demo {
            if !seeded { seeded = true; messages = Demo.chat(for: agent) }
            return
        }
        guard let api = store.api else { return }
        if issueId == nil {
            issueId = store.issues.first { $0.title == threadTitle && $0.assigneeAgentId == agent.id }?.id
        }
        guard let id = issueId else { return }
        if let cs: [Comment] = try? await api.list("/issues/\(id)/comments") {
            messages = cs.sorted { ($0.createdAt ?? "") < ($1.createdAt ?? "") }.map {
                ChatMessage(id: $0.id, text: $0.body ?? "", mine: $0.authorUserId != nil && $0.authorAgentId == nil)
            }
        }
    }

    func send(_ text: String, _ store: Store) async {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        messages.append(ChatMessage(id: UUID().uuidString, text: t, mine: true))
        if store.demo {
            typing = true
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            typing = false
            messages.append(Demo.reply(to: t, agent: agent))
            return
        }
        guard let api = store.api, let cid = store.company?.id else { return }
        do {
            if issueId == nil {
                let data = try await api.raw("/companies/\(cid)/issues", method: "POST", body: [
                    "title": threadTitle, "status": "todo", "assigneeAgentId": agent.id,
                    "description": "Fil de discussion créé depuis l'appli Paperclip pour iPhone."])
                if let o = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    issueId = (o["id"] as? String) ?? ((o["issue"] as? [String: Any])?["id"] as? String)
                }
            }
            if let id = issueId {
                _ = try await api.raw("/issues/\(id)/comments", method: "POST", body: ["body": t])
                typing = true
            }
        } catch {
            store.error = error.localizedDescription
        }
        await reload(store)
    }
}
