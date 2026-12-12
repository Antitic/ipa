import Foundation

/// JSON libre (payload des approbations, etc.).
enum JSON: Codable, Hashable {
    case string(String), number(Double), bool(Bool), array([JSON]), object([String: JSON]), null

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let n = try? c.decode(Double.self) { self = .number(n) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else if let a = try? c.decode([JSON].self) { self = .array(a) }
        else if let o = try? c.decode([String: JSON].self) { self = .object(o) }
        else { self = .null }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .string(let s): try c.encode(s)
        case .number(let n): try c.encode(n)
        case .bool(let b): try c.encode(b)
        case .array(let a): try c.encode(a)
        case .object(let o): try c.encode(o)
        case .null: try c.encodeNil()
        }
    }

    var any: Any {
        switch self {
        case .string(let s): return s
        case .number(let n): return n == n.rounded() && abs(n) < 1e15 ? Int(n) as Any : n as Any
        case .bool(let b): return b
        case .array(let a): return a.map(\.any)
        case .object(let o): return o.mapValues(\.any)
        case .null: return NSNull()
        }
    }
    var string: String? { if case .string(let s) = self { return s }; return nil }
    subscript(key: String) -> JSON? { if case .object(let o) = self { return o[key] }; return nil }
}

struct Company: Codable, Identifiable, Hashable {
    let id: String
    var name: String?
    var issuePrefix: String?
    var budgetMonthlyCents: Double?
    var spentMonthlyCents: Double?
}

struct Agent: Codable, Identifiable, Hashable {
    let id: String
    var name: String
    var role: String?
    var title: String?
    var status: String?
    var budgetMonthlyCents: Double?
    var spentMonthlyCents: Double?
    var reportsTo: String?
    var adapterType: String? = nil
    var adapterConfig: JSON? = nil

    var isRunning: Bool { status == "running" }
    var isPaused: Bool { status == "paused" }

    var statusLabel: String {
        switch status ?? "" {
        case "running": return "en cours"
        case "paused": return "en pause"
        case "error": return "erreur"
        case "terminated": return "arrêté"
        case "pending_approval": return "à approuver"
        default: return "inactif"
        }
    }

    var subtitle: String {
        if let t = title, !t.isEmpty { return t }
        switch role ?? "" {
        case "ceo": return "Dirige la société"
        case "engineer": return "Code et corrige les bugs"
        case "devops": return "Gère l'infrastructure"
        case "designer": return "Conçoit les visuels"
        default: return (role ?? "agent").capitalized
        }
    }
}

struct Issue: Codable, Identifiable, Hashable {
    let id: String
    var identifier: String?
    var title: String?
    var status: String?
    var priority: String?
    var assigneeAgentId: String?
    var description: String?
    var conversationAgentId: String? = nil
    var updatedAt: String? = nil
    var createdAt: String? = nil

    var isChat: Bool { conversationAgentId != nil }

    var group: String {
        switch status ?? "" {
        case "in_review": return "val"
        case "done", "cancelled": return "done"
        default: return "run"
        }
    }

    var statusLabel: String {
        switch status ?? "" {
        case "in_progress": return "en cours"
        case "in_review": return "à valider"
        case "done": return "terminée"
        case "cancelled": return "annulée"
        case "blocked": return "bloquée"
        case "backlog": return "en attente"
        default: return "à faire"
        }
    }

    var progress: Double {
        switch status ?? "" {
        case "done": return 1
        case "in_review": return 0.9
        case "in_progress": return 0.5
        case "blocked": return 0.3
        default: return 0.05
        }
    }
}

struct Approval: Codable, Identifiable, Hashable {
    let id: String
    var type: String?
    var status: String?
    var requestedByAgentId: String?
    var payload: JSON?

    var title: String {
        if let n = payload?["name"]?.string ?? payload?["title"]?.string { return n }
        return kind
    }

    var kind: String {
        switch type ?? "" {
        case "hire_agent": return "Recrutement d'un agent"
        case "approve_ceo_strategy": return "Stratégie du CEO"
        case "budget_override_required": return "Dépassement de budget"
        default: return (type ?? "Demande").replacingOccurrences(of: "_", with: " ").capitalized
        }
    }

    var detail: String? { payload?["reason"]?.string ?? payload?["description"]?.string ?? payload?["summary"]?.string }
}

struct Comment: Codable, Identifiable, Hashable {
    let id: String
    var body: String?
    var authorAgentId: String?
    var authorUserId: String?
    var authorType: String? = nil
    var createdAt: String?

    var fromUser: Bool {
        if let t = authorType { return t == "user" }
        return authorUserId != nil && authorAgentId == nil
    }
}

struct Dashboard: Codable {
    struct Agents: Codable { var active: Double?; var running: Double?; var paused: Double?; var error: Double? }
    struct Tasks: Codable { var open: Double?; var inProgress: Double?; var blocked: Double?; var done: Double? }
    struct Costs: Codable { var monthSpendCents: Double?; var monthBudgetCents: Double?; var monthUtilizationPercent: Double? }
    var agents: Agents?
    var tasks: Tasks?
    var costs: Costs?
    var pendingApprovals: Double?
}

struct ChatMessage: Identifiable, Hashable {
    let id: String
    var text: String
    var mine: Bool
    var card: [String]? = nil
    var date: String? = nil
    var pending = false
}
