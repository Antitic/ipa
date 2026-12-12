import SwiftUI

/// Sélecteur de société (comme le haut de la barre latérale de Paperclip).
struct CompanyMenu: View {
    @EnvironmentObject var store: Store

    var body: some View {
        Menu {
            ForEach(store.companies) { c in
                Button {
                    Task { await store.selectCompany(c) }
                } label: {
                    if c.id == store.company?.id { Label(c.name ?? "Société", systemImage: "checkmark") }
                    else { Text(c.name ?? "Société") }
                }
            }
        } label: {
            HStack(spacing: 8) {
                Text(String((store.company?.name ?? "P").prefix(1)).uppercased())
                    .font(.inter(12, .bold)).foregroundStyle(Color.pcPrimaryFg)
                    .frame(width: 22, height: 22)
                    .background(Color.pcPrimary, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                Text(store.company?.name ?? "Paperclip").font(.inter(15, .semibold)).foregroundStyle(Color.pcFg).lineLimit(1)
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .semibold)).foregroundStyle(Color.pcDim)
            }
        }
    }
}

struct ErrorBanner: View {
    let text: String
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle").foregroundStyle(Color.stTodo)
            Text(text).font(.inter(13)).foregroundStyle(Color.pcFg)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Color.stTodo.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.stTodo.opacity(0.3)))
    }
}

struct HomeView: View {
    @EnvironmentObject var store: Store
    @State private var newTask = false
    @State private var newAgent = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if let e = store.error { ErrorBanner(text: e) }
                    metrics
                    inbox
                    pinnedChats
                    attention
                    running
                    recent
                    finished
                }
                .padding(16)
            }
            .refreshable { await store.refresh() }
            .pcScreen()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { CompanyMenu() }
                ToolbarItem(placement: .topBarTrailing) {
                    if store.loading { ProgressView().tint(Color.pcMutedFg) }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { newTask = true } label: { Label("Nouvelle tâche", systemImage: "circle.dashed") }
                        Button { newAgent = true } label: { Label("Nouvel agent", systemImage: "person.badge.plus") }
                    } label: { Image(systemName: "plus") }
                }
            }
            .navigationDestination(for: Issue.self) { IssueDetailView(issue: $0) }
            .navigationDestination(for: Agent.self) { AgentDetailView(agent: $0) }
            .sheet(isPresented: $newTask) { NewTaskSheet() }
            .sheet(isPresented: $newAgent) { NewAgentSheet() }
        }
    }

    // MARK: Chiffres

    private var metrics: some View {
        let running = store.agents.filter { $0.status == "running" }.count
        let blocked = store.issues.filter { $0.status == "blocked" }.count
        let review = store.issues.filter { $0.status == "in_review" }.count
        let spent = store.dashboard?.costs?.monthSpendCents ?? store.agents.reduce(0) { $0 + ($1.spentMonthlyCents ?? 0) }
        let budget = store.dashboard?.costs?.monthBudgetCents ?? store.company?.budgetMonthlyCents
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            Metric(label: "Agents actifs", value: "\(running)", sub: "sur \(store.agents.count)", dot: running > 0 ? Color.stProgress : nil)
            Metric(label: "Tâches ouvertes", value: "\(store.openIssues.count)", sub: review > 0 ? "\(review) à valider" : "en cours", dot: review > 0 ? Color.stReview : nil)
            Metric(label: "Bloquées", value: "\(blocked)", sub: blocked > 0 ? "à débloquer" : "rien à signaler", dot: blocked > 0 ? Color.stBlocked : nil)
            Metric(label: "Dépenses du mois", value: euros(spent), sub: budget.map { "budget \(euros($0))" } ?? "ce mois-ci", dot: nil,
                   progress: budget.flatMap { $0 > 0 ? spent / $0 : nil })
        }
    }

    // MARK: Boîte de réception (approbations)

    @ViewBuilder private var inbox: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "Boîte de réception", trailing: store.pendingApprovals.isEmpty ? nil : "\(store.pendingApprovals.count)")
            if store.pendingApprovals.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle").foregroundStyle(Color.stDone)
                    Text("Rien à approuver pour l'instant.").font(.inter(14)).foregroundStyle(Color.pcMutedFg)
                }
                .card()
            } else {
                ForEach(store.pendingApprovals) { ApprovalCard(approval: $0) }
            }
        }
    }

    @ViewBuilder private var pinnedChats: some View {
        let list = store.agents.filter { store.pinned.contains($0.id) }
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(text: "Chats épinglés")
                VStack(spacing: 0) {
                    ForEach(Array(list.enumerated()), id: \.element.id) { i, a in
                        NavigationLink { ChatView(agent: a) } label: { ChatRow(agent: a) }
                        if i < list.count - 1 { Divider1().padding(.leading, 62) }
                    }
                }
                .glassPanel(14)
            }
        }
    }

    @ViewBuilder private var attention: some View {
        let list = store.issues.filter { $0.status == "blocked" }
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(text: "Bloquées", trailing: "\(list.count)")
                IssueList(issues: Array(list.prefix(4)))
            }
        }
    }

    @ViewBuilder private var finished: some View {
        let list = store.issues.filter { $0.status == "done" }.sorted { ($0.updatedAt ?? "") > ($1.updatedAt ?? "") }
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(text: "Terminées récemment")
                IssueList(issues: Array(list.prefix(3)))
            }
        }
    }

    @ViewBuilder private var running: some View {
        let active = store.agents.filter { $0.status == "running" }
        if !active.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(text: "En train de travailler")
                VStack(spacing: 0) {
                    ForEach(Array(active.enumerated()), id: \.element.id) { i, a in
                        NavigationLink(value: a) {
                            HStack(spacing: 12) {
                                AgentAvatar(name: a.name, status: a.status, size: 30)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(a.name).font(.inter(14, .medium)).foregroundStyle(Color.pcFg)
                                    Text(currentTask(a) ?? a.subtitle).font(.inter(12)).foregroundStyle(Color.pcMutedFg).lineLimit(1)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.pcDim)
                            }
                            .padding(.horizontal, 14).padding(.vertical, 11)
                        }
                        if i < active.count - 1 { Divider1().padding(.leading, 56) }
                    }
                }
                .glassPanel(14)
            }
        }
    }

    @ViewBuilder private var recent: some View {
        let list = Array(store.openIssues.filter { $0.status != "blocked" }.prefix(6))
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(text: "Tâches récentes")
                IssueList(issues: list)
            }
        }
    }

    private func currentTask(_ a: Agent) -> String? {
        store.issues.first { $0.assigneeAgentId == a.id && $0.status == "in_progress" }?.title
    }
}

struct Metric: View {
    let label: String
    let value: String
    let sub: String
    var dot: Color?
    var progress: Double? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if let dot { Circle().fill(dot).frame(width: 6, height: 6) }
                Text(label).font(.inter(12, .medium)).foregroundStyle(Color.pcMutedFg).lineLimit(1)
            }
            Text(value).font(.inter(24, .semibold)).foregroundStyle(Color.pcFg).lineLimit(1).minimumScaleFactor(0.6)
            if let progress {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.pcMuted)
                        Capsule().fill(progress > 0.9 ? Color.stBlocked : Color.pcFg).frame(width: g.size.width * min(max(progress, 0), 1))
                    }
                }
                .frame(height: 4)
            }
            Text(sub).font(.mono(11)).foregroundStyle(Color.pcDim).lineLimit(1)
        }
        .card(14)
    }
}

struct ApprovalCard: View {
    @EnvironmentObject var store: Store
    let approval: Approval

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                StatusBadge(text: approval.kind, color: .ask)
                Spacer()
                if let a = store.agent(approval.requestedByAgentId) {
                    HStack(spacing: 6) {
                        AgentAvatar(name: a.name, size: 18)
                        Text(a.name).font(.inter(12)).foregroundStyle(Color.pcMutedFg)
                    }
                }
            }
            Text(approval.title).font(.inter(15, .semibold)).foregroundStyle(Color.pcFg)
            if let d = approval.detail {
                Text(d).font(.inter(13)).foregroundStyle(Color.pcMutedFg).lineLimit(4)
            }
            HStack(spacing: 8) {
                Button("Refuser") { Task { await store.decide(approval, approve: false) } }
                    .buttonStyle(PCButtonStyle(kind: .ghost))
                Button("Approuver") { Task { await store.decide(approval, approve: true) } }
                    .buttonStyle(PCButtonStyle(kind: .primary))
            }
            .padding(.top, 2)
        }
        .card()
    }
}

/// Liste de tâches façon Paperclip : icône de statut, identifiant, titre, assigné.
struct IssueList: View {
    @EnvironmentObject var store: Store
    let issues: [Issue]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(issues.enumerated()), id: \.element.id) { i, issue in
                NavigationLink(value: issue) { IssueRow(issue: issue) }
                if i < issues.count - 1 { Divider1().padding(.leading, 40) }
            }
        }
        .glassPanel(14)
    }
}

struct IssueRow: View {
    @EnvironmentObject var store: Store
    let issue: Issue

    var body: some View {
        HStack(spacing: 12) {
            StatusIcon(status: issue.status)
            VStack(alignment: .leading, spacing: 3) {
                Text(issue.title ?? "Sans titre").font(.inter(14)).foregroundStyle(Color.pcFg).lineLimit(2)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 6) {
                    if let id = issue.identifier { Text(id).font(.mono(11)).foregroundStyle(Color.pcDim) }
                    Text(issue.statusLabel).font(.inter(11)).foregroundStyle(TaskStatus.color(issue.status))
                }
            }
            Spacer(minLength: 8)
            if let a = store.agent(issue.assigneeAgentId) { AgentAvatar(name: a.name, size: 22) }
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
        .contentShape(Rectangle())
    }
}
