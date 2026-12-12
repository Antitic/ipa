import SwiftUI

struct TasksView: View {
    @EnvironmentObject var store: Store
    @State private var filter = 0
    @State private var newTask = false
    @State private var search = ""

    private let filters = ["Ouvertes", "À valider", "Bloquées", "Terminées"]

    private var shown: [Issue] {
        let base: [Issue]
        switch filter {
        case 1: base = store.issues.filter { $0.status == "in_review" }
        case 2: base = store.issues.filter { $0.status == "blocked" }
        case 3: base = store.issues.filter { ["done", "cancelled"].contains($0.status ?? "") }
        default: base = store.openIssues
        }
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        let filtered = q.isEmpty ? base : base.filter {
            ($0.title ?? "").lowercased().contains(q) || ($0.identifier ?? "").lowercased().contains(q)
        }
        return filtered.sorted { order($0) < order($1) }
    }

    private func order(_ i: Issue) -> Int {
        ["in_progress": 0, "in_review": 1, "blocked": 2, "todo": 3, "backlog": 4, "done": 5, "cancelled": 6][i.status ?? ""] ?? 3
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(filters.indices, id: \.self) { i in
                                Button { filter = i } label: {
                                    Text(filters[i])
                                        .font(.inter(13, .medium))
                                        .foregroundStyle(filter == i ? Color.pcFg : Color.pcMutedFg)
                                        .padding(.horizontal, 12).frame(height: 30)
                                        .padding(.horizontal, 4)
                                        .glassCapsule(tint: filter == i ? Color.white.opacity(0.16) : nil, interactive: true)
                                }
                            }
                        }
                    }
                    if let e = store.error { ErrorBanner(text: e) }
                    if shown.isEmpty {
                        VStack(spacing: 8) {
                            StatusIcon(status: "todo", size: 22)
                            Text("Aucune tâche ici.").font(.inter(14)).foregroundStyle(Color.pcMutedFg)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 40)
                    } else {
                        IssueList(issues: shown)
                    }
                }
                .padding(16)
            }
            .searchable(text: $search, prompt: "Rechercher une tâche")
            .refreshable { await store.refresh() }
            .pcScreen()
            .navigationTitle("Tâches")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { newTask = true } label: { Image(systemName: "plus") }
                }
            }
            .navigationDestination(for: Issue.self) { IssueDetailView(issue: $0) }
            .navigationDestination(for: Agent.self) { AgentDetailView(agent: $0) }
            .sheet(isPresented: $newTask) { NewTaskSheet() }
        }
    }
}

struct NewTaskSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    var preset: Agent? = nil
    @State private var title = ""
    @State private var details = ""
    @State private var agentId: String?
    @State private var saving = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Titre").font(.inter(13, .medium)).foregroundStyle(Color.pcFg)
                        TextField("", text: $title, prompt: Text("Ex. Créer une VM Debian").foregroundColor(.pcDim)).pcField()
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Description").font(.inter(13, .medium)).foregroundStyle(Color.pcFg)
                        TextField("", text: $details, prompt: Text("Détails, contexte, critères…").foregroundColor(.pcDim), axis: .vertical)
                            .lineLimit(4...10)
                            .font(.inter(15)).foregroundStyle(Color.pcFg)
                            .padding(12)
                            .glassPanel(14)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Assigner à").font(.inter(13, .medium)).foregroundStyle(Color.pcFg)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                chip(nil, "Personne")
                                ForEach(store.agents) { chip($0.id, $0.name) }
                            }
                        }
                    }
                }
                .padding(16)
            }
            .pcScreen()
            .navigationTitle("Nouvelle tâche")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        saving = true
                        Task {
                            let ok = await store.createIssue(title: title, description: details, agent: store.agent(agentId))
                            saving = false
                            if ok { dismiss() }
                        }
                    } label: {
                        if saving { ProgressView() } else { Text("Créer").font(.inter(15, .semibold)) }
                    }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || saving)
                }
            }
            .onAppear { agentId = preset?.id }
        }
        .presentationDetents([.large])
    }

    private func chip(_ id: String?, _ name: String) -> some View {
        Button { agentId = id } label: {
            HStack(spacing: 6) {
                if id != nil { AgentAvatar(name: name, size: 18) }
                Text(name).font(.inter(13, .medium))
            }
            .foregroundStyle(agentId == id ? Color.pcFg : Color.pcMutedFg)
            .padding(.horizontal, 10).frame(height: 32)
            .padding(.horizontal, 4)
            .glassCapsule(tint: agentId == id ? Color.white.opacity(0.18) : nil, interactive: true)
        }
    }
}

// MARK: - Détail d'une tâche

struct IssueDetailView: View {
    @EnvironmentObject var store: Store
    let issue: Issue
    @State private var comments: [Comment] = []
    @State private var draft = ""
    @State private var sending = false
    @State private var loadError: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        if let id = issue.identifier { Text(id).font(.mono(12)).foregroundStyle(Color.pcDim) }
                        HStack(spacing: 5) {
                            StatusIcon(status: issue.status, size: 12)
                            Text(issue.statusLabel).font(.inter(12, .medium)).foregroundStyle(TaskStatus.color(issue.status))
                        }
                    }
                    Text(issue.title ?? "Sans titre").font(.inter(22, .semibold)).foregroundStyle(Color.pcFg)
                    if let a = store.agent(issue.assigneeAgentId) {
                        NavigationLink(value: a) {
                            HStack(spacing: 8) {
                                AgentAvatar(name: a.name, status: a.status, size: 22)
                                Text(a.name).font(.inter(13, .medium)).foregroundStyle(Color.pcFg)
                                Text("· \(a.statusLabel)").font(.inter(13)).foregroundStyle(Color.pcMutedFg)
                            }
                        }
                    }
                }
                if let d = issue.description, !d.isEmpty {
                    Text(md(d)).font(.inter(14)).foregroundStyle(Color.pcFg.opacity(0.9)).textSelection(.enabled)
                        .card()
                }
                SectionLabel(text: "Activité", trailing: comments.isEmpty ? nil : "\(comments.count)")
                if let e = loadError { ErrorBanner(text: e) }
                if comments.isEmpty && loadError == nil {
                    Text("Pas encore de commentaire.").font(.inter(13)).foregroundStyle(Color.pcDim)
                }
                ForEach(comments) { c in
                    let a = store.agent(c.authorAgentId)
                    HStack(alignment: .top, spacing: 10) {
                        if let a { AgentAvatar(name: a.name, size: 24) }
                        else {
                            Image(systemName: "person.fill").font(.system(size: 11)).foregroundStyle(Color.pcMutedFg)
                                .frame(width: 24, height: 24).background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 7))
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text(a?.name ?? "Toi").font(.inter(13, .semibold)).foregroundStyle(Color.pcFg)
                                if let r = relativeDate(c.createdAt) { Text(r).font(.mono(11)).foregroundStyle(Color.pcDim) }
                            }
                            Text(md(c.body ?? "")).font(.inter(14)).foregroundStyle(Color.pcFg.opacity(0.92)).textSelection(.enabled)
                        }
                    }
                }
            }
            .padding(16)
        }
        .safeAreaInset(edge: .bottom) {
            Composer(text: $draft, placeholder: "Commenter…", sending: sending) { send() }
        }
        .pcScreen()
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        if store.demo { return }
        guard let api = store.api else { return }
        do {
            let cs: [Comment] = try await api.list("/issues/\(issue.id)/comments")
            comments = cs.sorted { ($0.createdAt ?? "") < ($1.createdAt ?? "") }
            loadError = nil
        } catch { loadError = error.localizedDescription }
    }

    private func send() {
        let t = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        if store.demo {
            comments.append(Comment(id: UUID().uuidString, body: t, authorAgentId: nil, authorUserId: "me", createdAt: nil))
            draft = ""
            return
        }
        sending = true
        Task {
            defer { sending = false }
            do {
                _ = try await store.api?.raw("/issues/\(issue.id)/comments", method: "POST", body: ["body": t])
                draft = ""
                await load()
            } catch { loadError = error.localizedDescription }
        }
    }
}

func md(_ s: String) -> AttributedString {
    (try? AttributedString(markdown: s, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(s)
}

/// Zone de saisie en bas d'écran (chat et commentaires).
struct Composer: View {
    @Binding var text: String
    var placeholder: String
    var sending = false
    var hasAttachments = false
    var onPhotos: (() -> Void)? = nil
    var onFiles: (() -> Void)? = nil
    var onSend: () -> Void
    @StateObject private var dictation = Dictation()

    private var empty: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !hasAttachments }

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            if let onPhotos, let onFiles {
                Menu {
                    Button(action: onPhotos) { Label("Photos", systemImage: "photo") }
                    Button(action: onFiles) { Label("Fichiers", systemImage: "doc") }
                } label: {
                    Image(systemName: "paperclip").font(.system(size: 17)).foregroundStyle(Color.pcMutedFg).frame(width: 40, height: 48)
                }
            }
            TextField("", text: $text, prompt: Text(placeholder).foregroundColor(.pcDim), axis: .vertical)
                .lineLimit(1...6)
                .font(.inter(15)).foregroundStyle(Color.pcFg)
                .padding(.horizontal, 12).padding(.vertical, 10)
            Button { dictation.toggle(current: text) { text = $0 } } label: {
                Image(systemName: dictation.active ? "mic.fill" : "mic").font(.system(size: 17))
                    .foregroundStyle(dictation.active ? Color.stBlocked : Color.pcMutedFg).frame(width: 36, height: 48)
            }
            Button {
                dictation.stop()
                onSend()
            } label: {
                Group {
                    if sending { ProgressView().tint(Color.pcPrimaryFg) }
                    else { Image(systemName: "arrow.up").font(.system(size: 14, weight: .bold)) }
                }
                .foregroundStyle(Color.pcPrimaryFg)
                .frame(width: 36, height: 36)
                .glassCircle(tint: empty ? Color.pcDim : Color.pcPrimary, interactive: true)
            }
            .disabled(empty || sending)
            .padding(6)
        }
        .glassPanel(18)
        .padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 8)
        .onDisappear { dictation.stop() }
        .alert("Dictée", isPresented: Binding(get: { dictation.error != nil }, set: { if !$0 { dictation.error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(dictation.error ?? "") }
    }
}
