import Foundation

/// Données de démonstration (mode démo, captures d'écran).
enum Demo {
    static let company = Company(id: "demo", name: "Société Paperclip", issuePrefix: "PAP",
                                 budgetMonthlyCents: 10000, spentMonthlyCents: 4200)

    static let agents: [Agent] = [
        Agent(id: "a-ceo", name: "CEO", role: "ceo", title: "Dirige la société", status: "running", budgetMonthlyCents: 3000, spentMonthlyCents: 1120, reportsTo: nil),
        Agent(id: "a-dev", name: "Dev", role: "engineer", title: "Code et corrige les bugs", status: "running", budgetMonthlyCents: 4000, spentMonthlyCents: 1940, reportsTo: "a-ceo"),
        Agent(id: "a-infra", name: "Infra", role: "devops", title: "Gère Proxmox et les VM", status: "running", budgetMonthlyCents: 2000, spentMonthlyCents: 810, reportsTo: "a-ceo"),
        Agent(id: "a-design", name: "Graphiste", role: "designer", title: "Attend ta réponse", status: "paused", budgetMonthlyCents: 1000, spentMonthlyCents: 425, reportsTo: "a-ceo")
    ]

    static let issues: [Issue] = [
        Issue(id: "i12", identifier: "PAP-12", title: "Créer la VM Debian 12 de test", status: "in_progress", priority: nil, assigneeAgentId: "a-infra", description: nil),
        Issue(id: "i11", identifier: "PAP-11", title: "Corriger le bug de l'export", status: "in_progress", priority: nil, assigneeAgentId: "a-dev", description: nil),
        Issue(id: "i10", identifier: "PAP-10", title: "Plan de la semaine", status: "todo", priority: nil, assigneeAgentId: "a-ceo", description: nil),
        Issue(id: "i13", identifier: "PAP-13", title: "Choisir le logo", status: "in_review", priority: nil, assigneeAgentId: "a-design", description: nil),
        Issue(id: "i09", identifier: "PAP-09", title: "Maquette de la page d'accueil", status: "blocked", priority: nil, assigneeAgentId: "a-design", description: nil),
        Issue(id: "i08", identifier: "PAP-08", title: "Installer Proxmox", status: "done", priority: nil, assigneeAgentId: "a-infra", description: nil)
    ]

    static let approvals: [Approval] = [
        Approval(id: "ap1", type: "hire_agent", status: "pending", requestedByAgentId: "a-infra",
                 payload: .object(["name": .string("Accès à l'API Proxmox"),
                                   "reason": .string("Pour créer des VM et ajouter des ISO")]))
    ]

    static let dashboard = Dashboard(
        agents: .init(active: 4, running: 3, paused: 1, error: 0),
        tasks: .init(open: 3, inProgress: 2, blocked: 1, done: 1),
        costs: .init(monthSpendCents: 4200, monthBudgetCents: 10000, monthUtilizationPercent: 42),
        pendingApprovals: 1)

    static func chat(for agent: Agent) -> [ChatMessage] {
        if agent.name == "Infra" {
            return [
                ChatMessage(id: "m1", text: "Crée-moi une VM Debian 12, 2 cœurs, 4 Go de RAM.", mine: true),
                ChatMessage(id: "m2", text: "OK, je télécharge l'ISO puis je crée la VM sur Proxmox.", mine: false),
                ChatMessage(id: "m3", text: "", mine: false, card: ["proxmox · VM 104", "✓ ISO debian-12 téléchargée", "✓ VM créée (2 cœurs, 4 Go)", "… Démarrage"]),
                ChatMessage(id: "m4", text: "Elle est prête dans une minute. Tu veux que j'y installe Docker ?", mine: false)
            ]
        }
        return [ChatMessage(id: "g1", text: "Salut ! Dis-moi ce que tu veux que je fasse.", mine: false)]
    }

    static func reply(to text: String, agent: Agent) -> ChatMessage {
        let lower = text.lowercased()
        if agent.name == "Infra", lower.contains("vm") || lower.contains("docker") || lower.contains("iso") {
            return ChatMessage(id: UUID().uuidString, text: "Reçu. Je m'en occupe côté Proxmox et je te préviens dès que c'est fait.", mine: false)
        }
        let generic = ["Compris, je m'en occupe.", "Noté. Je te fais un point un peu plus tard.", "OK, je démarre tout de suite."]
        return ChatMessage(id: UUID().uuidString, text: generic[abs(text.count) % generic.count], mine: false)
    }
}
