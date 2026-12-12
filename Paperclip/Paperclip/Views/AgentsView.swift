import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct AgentsView: View {
    @EnvironmentObject var store: Store
    @State private var newAgent = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let e = store.error { ErrorBanner(text: e) }
                    VStack(spacing: 0) {
                        ForEach(Array(store.agents.enumerated()), id: \.element.id) { i, a in
                            NavigationLink(value: a) { AgentRow(agent: a) }
                            if i < store.agents.count - 1 { Divider1().padding(.leading, 62) }
                        }
                    }
                    .glassPanel(14)
                    if store.agents.isEmpty {
                        Text("Aucun agent dans cette société.").font(.inter(14)).foregroundStyle(Color.pcMutedFg)
                            .frame(maxWidth: .infinity).padding(.vertical, 40)
                    }
                }
                .padding(16)
            }
            .refreshable { await store.refresh() }
            .pcScreen()
            .navigationTitle("Agents")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { newAgent = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $newAgent) { NewAgentSheet() }
            .navigationDestination(for: Agent.self) { AgentDetailView(agent: $0) }
            .navigationDestination(for: Issue.self) { IssueDetailView(issue: $0) }
        }
    }
}

struct AgentRow: View {
    @EnvironmentObject var store: Store
    let agent: Agent

    var body: some View {
        HStack(spacing: 12) {
            AgentAvatar(name: agent.name, status: agent.status, size: 36)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(agent.name).font(.inter(15, .medium)).foregroundStyle(Color.pcFg)
                    if let r = agent.role, !r.isEmpty { Text(r).font(.mono(10)).foregroundStyle(Color.pcDim) }
                }
                Text(agent.subtitle).font(.inter(12)).foregroundStyle(Color.pcMutedFg).lineLimit(1)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 3) {
                Text(agent.statusLabel).font(.inter(11, .medium)).foregroundStyle(agentStatusColor(agent.status))
                if let s = agent.spentMonthlyCents, s > 0 { Text(euros(s)).font(.mono(11)).foregroundStyle(Color.pcDim) }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

struct AgentDetailView: View {
    @EnvironmentObject var store: Store
    let agent: Agent
    @State private var newTask = false

    private var live: Agent { store.agents.first { $0.id == agent.id } ?? agent }
    private var tasks: [Issue] { store.issues.filter { $0.assigneeAgentId == agent.id && !["done", "cancelled"].contains($0.status ?? "") } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 14) {
                    AgentAvatar(name: live.name, status: live.status, size: 56)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(live.name).font(.inter(22, .semibold)).foregroundStyle(Color.pcFg)
                        Text(live.subtitle).font(.inter(13)).foregroundStyle(Color.pcMutedFg)
                        StatusBadge(text: live.statusLabel, color: agentStatusColor(live.status))
                    }
                }

                HStack(spacing: 8) {
                    NavigationLink { ChatView(agent: live) } label: {
                        Label("Discuter", systemImage: "bubble.left").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PCButtonStyle(kind: .primary))
                    Button { newTask = true } label: { Label("Tâche", systemImage: "plus").frame(maxWidth: .infinity) }
                        .buttonStyle(PCButtonStyle(kind: .secondary))
                }

                if let b = live.budgetMonthlyCents, b > 0 {
                    let spent = live.spentMonthlyCents ?? 0
                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel(text: "Budget du mois", trailing: "\(Int(spent / b * 100)) %")
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.pcMuted)
                                Capsule().fill(spent / b > 0.9 ? Color.stBlocked : Color.pcFg).frame(width: g.size.width * min(spent / b, 1))
                            }
                        }
                        .frame(height: 5)
                        Text("\(euros(spent)) sur \(euros(b))").font(.mono(12)).foregroundStyle(Color.pcMutedFg)
                    }
                    .card()
                }

                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel(text: "Tâches en cours", trailing: tasks.isEmpty ? nil : "\(tasks.count)")
                    if tasks.isEmpty {
                        Text("Aucune tâche assignée.").font(.inter(13)).foregroundStyle(Color.pcDim)
                    } else {
                        IssueList(issues: tasks)
                    }
                }

                if live.status != "terminated" {
                    Button {
                        Task { await store.setPaused(live, live.status != "paused") }
                    } label: {
                        Label(live.status == "paused" ? "Reprendre l'agent" : "Mettre en pause",
                              systemImage: live.status == "paused" ? "play" : "pause")
                    }
                    .buttonStyle(PCButtonStyle(kind: live.status == "paused" ? .secondary : .danger))
                }
            }
            .padding(16)
        }
        .pcScreen()
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $newTask) { NewTaskSheet(preset: live) }
    }
}

// MARK: - Chats

struct ChatsView: View {
    @EnvironmentObject var store: Store
    @State private var openChat = ProcessInfo.processInfo.arguments.contains("-chat")
    @State private var renaming: Agent?
    @State private var newName = ""
    @State private var showArchived = false

    var body: some View {
        let visible = store.agents.filter { !store.archived.contains($0.id) }
        let pinned = visible.filter { store.pinned.contains($0.id) }
        let others = visible.filter { !store.pinned.contains($0.id) }
        let archived = store.agents.filter { store.archived.contains($0.id) }
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Appui long sur un chat pour l'épingler, le renommer ou l'archiver.")
                        .font(.inter(13)).foregroundStyle(Color.pcMutedFg)
                    if !pinned.isEmpty {
                        SectionLabel(text: "Épinglés")
                        list(pinned)
                        SectionLabel(text: "Tous les chats")
                    }
                    if !others.isEmpty { list(others) }
                    if !archived.isEmpty {
                        Button { showArchived.toggle() } label: {
                            SectionLabel(text: showArchived ? "Masquer les archivés" : "Archivés", trailing: "\(archived.count)")
                        }
                        if showArchived { list(archived) }
                    }
                }
                .padding(16)
            }
            .refreshable { await store.refresh() }
            .pcScreen()
            .navigationTitle("Chats")
            .navigationDestination(isPresented: $openChat) {
                if let a = store.agents.first(where: { $0.name == "Infra" }) ?? store.agents.first { ChatView(agent: a) }
            }
            .alert("Renommer le chat", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
                TextField("Nom", text: $newName)
                Button("Annuler", role: .cancel) {}
                Button("OK") { if let a = renaming { store.rename(a, newName) } }
            }
        }
    }

    private func list(_ agents: [Agent]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(agents.enumerated()), id: \.element.id) { i, a in
                NavigationLink { ChatView(agent: a) } label: { ChatRow(agent: a) }
                    .contextMenu {
                        Button { store.togglePin(a) } label: {
                            Label(store.pinned.contains(a.id) ? "Désépingler" : "Épingler", systemImage: store.pinned.contains(a.id) ? "pin.slash" : "pin")
                        }
                        Button { newName = store.chatName(a); renaming = a } label: { Label("Renommer", systemImage: "pencil") }
                        Button { store.toggleArchive(a) } label: {
                            Label(store.archived.contains(a.id) ? "Désarchiver" : "Archiver", systemImage: "archivebox")
                        }
                    }
                if i < agents.count - 1 { Divider1().padding(.leading, 62) }
            }
        }
        .glassPanel(14)
    }
}

struct ChatRow: View {
    @EnvironmentObject var store: Store
    let agent: Agent

    var body: some View {
        let chat = store.chat(for: agent)
        HStack(spacing: 12) {
            AgentAvatar(name: agent.name, status: agent.status, size: 36)
            VStack(alignment: .leading, spacing: 3) {
                Text(store.chatName(agent)).font(.inter(15, .medium)).foregroundStyle(Color.pcFg)
                Text(chat?.title.flatMap { $0.hasPrefix("Chat with") ? nil : $0 } ?? (chat == nil ? "Démarrer une conversation" : agent.subtitle))
                    .font(.inter(12)).foregroundStyle(Color.pcMutedFg).lineLimit(1)
            }
            Spacer()
            if store.pinned.contains(agent.id) { Image(systemName: "pin.fill").font(.system(size: 11)).foregroundStyle(Color.pcMutedFg) }
            if let r = relativeDate(chat?.updatedAt) { Text(r).font(.mono(11)).foregroundStyle(Color.pcDim) }
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.pcDim)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

struct ChatView: View {
    @EnvironmentObject var store: Store
    @StateObject private var model: ChatModel
    @State private var draft = ""
    @State private var sending = false
    @State private var pickPhotos = false
    @State private var pickFiles = false
    @State private var photos: [PhotosPickerItem] = []
    let agent: Agent

    init(agent: Agent) {
        self.agent = agent
        _model = StateObject(wrappedValue: ChatModel(agent: agent))
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    if model.messages.isEmpty {
                        VStack(spacing: 10) {
                            AgentAvatar(name: agent.name, status: agent.status, size: 48)
                            Text("Écris à \(agent.name)").font(.inter(16, .semibold)).foregroundStyle(Color.pcFg)
                            Text(agent.subtitle).font(.inter(13)).foregroundStyle(Color.pcMutedFg)
                        }
                        .frame(maxWidth: .infinity).padding(.top, 80)
                    }
                    ForEach(model.messages) { m in
                        MessageRow(message: m, agent: agent).id(m.id)
                    }
                    if model.typing {
                        HStack(spacing: 10) {
                            AgentAvatar(name: agent.name, size: 24)
                            TypingDots()
                        }
                        .id("typing")
                    }
                    if !model.live.isEmpty {
                        MessageRow(message: ChatMessage(id: "live", text: model.live, mine: false), agent: agent).id("live")
                    }
                    if let e = model.error { ErrorBanner(text: e) }
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: model.messages.count) { _, _ in
                if let id = model.messages.last?.id { withAnimation { proxy.scrollTo(id, anchor: .bottom) } }
            }
            .onChange(of: model.live) { _, t in
                if !t.isEmpty { proxy.scrollTo("live", anchor: .bottom) }
            }
            .onChange(of: model.typing) { _, t in
                if t { withAnimation { proxy.scrollTo("typing", anchor: .bottom) } }
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 6) {
                if !model.attachments.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(model.attachments) { f in
                                Button { model.attachments.removeAll { $0.id == f.id } } label: {
                                    Label(f.name, systemImage: "xmark.circle.fill").font(.inter(12)).foregroundStyle(Color.pcFg)
                                        .lineLimit(1).padding(.horizontal, 12).frame(height: 32).glassCapsule(interactive: true)
                                }
                            }
                        }
                        .padding(.horizontal, 12)
                    }
                }
                Composer(text: $draft, placeholder: "Message à \(agent.name)…", sending: sending,
                         hasAttachments: !model.attachments.isEmpty,
                         onPhotos: { pickPhotos = true }, onFiles: { pickFiles = true }) {
                    let t = draft
                    draft = ""
                    sending = true
                    Task {
                        await model.send(t, store)
                        if model.error != nil && draft.isEmpty { draft = t }
                        sending = false
                    }
                }
            }
        }
        .photosPicker(isPresented: $pickPhotos, selection: $photos, maxSelectionCount: 5, matching: .images)
        .onChange(of: photos) { _, items in
            guard !items.isEmpty else { return }
            photos = []
            Task {
                for (n, item) in items.enumerated() {
                    if let d = try? await item.loadTransferable(type: Data.self), let jpg = UIImage(data: d)?.jpegData(compressionQuality: 0.85) {
                        model.attachments.append(PendingFile(name: "photo-\(n + 1).jpg", mime: "image/jpeg", data: jpg))
                    }
                }
            }
        }
        .fileImporter(isPresented: $pickFiles, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            for url in (try? result.get()) ?? [] {
                let ok = url.startAccessingSecurityScopedResource()
                defer { if ok { url.stopAccessingSecurityScopedResource() } }
                if let d = try? Data(contentsOf: url) {
                    let mime = UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
                    model.attachments.append(PendingFile(name: url.lastPathComponent, mime: mime, data: d))
                }
            }
        }
        .pcScreen()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                HStack(spacing: 8) {
                    AgentAvatar(name: agent.name, status: agent.status, size: 24)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(store.chatName(agent)).font(.inter(14, .semibold)).foregroundStyle(Color.pcFg)
                        Text(model.live.isEmpty ? agent.statusLabel : "écrit…").font(.inter(11)).foregroundStyle(agentStatusColor(agent.status))
                    }
                }
            }
        }
        .task {
            await model.reload(store)
            var tick = 0
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                await model.stream(store)
                tick += 1
                if tick % 3 == 0 { await model.reload(store) }
            }
        }
    }
}

struct MessageRow: View {
    let message: ChatMessage
    let agent: Agent

    var body: some View {
        if message.mine {
            HStack {
                Spacer(minLength: 50)
                Text(md(message.text))
                    .font(.inter(15)).foregroundStyle(Color.pcFg)
                    .padding(.horizontal, 12).padding(.vertical, 9)
                    .glassPanel(20, tint: Color.white.opacity(0.14))
                    .opacity(message.pending ? 0.6 : 1)
                    .textSelection(.enabled)
            }
        } else {
            HStack(alignment: .top, spacing: 10) {
                AgentAvatar(name: agent.name, size: 24)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text(agent.name).font(.inter(13, .semibold)).foregroundStyle(Color.pcFg)
                        if let r = relativeDate(message.date) { Text(r).font(.mono(11)).foregroundStyle(Color.pcDim) }
                    }
                    if !message.text.isEmpty {
                        Text(md(message.text)).font(.inter(15)).foregroundStyle(Color.pcFg.opacity(0.94)).textSelection(.enabled)
                    }
                    if let card = message.card {
                        VStack(alignment: .leading, spacing: 5) {
                            ForEach(card, id: \.self) { line in
                                Text(line).font(.mono(12))
                                    .foregroundStyle(line.hasPrefix("✓") ? Color.stDone : (line.hasPrefix("…") ? Color.stProgress : Color.pcMutedFg))
                            }
                        }
                        .card(12)
                    }
                }
                Spacer(minLength: 20)
            }
        }
    }
}

struct TypingDots: View {
    @State private var on = false
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<3) { i in
                Circle().fill(Color.pcMutedFg).frame(width: 6, height: 6)
                    .opacity(on ? 1 : 0.3)
                    .animation(.easeInOut(duration: 0.6).repeatForever().delay(Double(i) * 0.2), value: on)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .glassCapsule()
        .onAppear { on = true }
    }
}

struct NewAgentSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var mission = ""
    @State private var role = "general"
    @State private var modelId: String?
    @State private var saving = false

    private let roles = [("general", "Général"), ("engineer", "Développeur"), ("devops", "Infra"), ("designer", "Design"), ("researcher", "Recherche"), ("security", "Sécurité")]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let e = store.error { ErrorBanner(text: e) }
                    TextField("", text: $name, prompt: Text("Nom de l'agent").foregroundColor(.pcDim)).pcField()
                    TextField("", text: $mission, prompt: Text("Sa mission").foregroundColor(.pcDim), axis: .vertical)
                        .lineLimit(3...8).font(.inter(15)).foregroundStyle(Color.pcFg).padding(12).glassPanel(14)
                    VStack(spacing: 0) {
                        Picker("Rôle", selection: $role) { ForEach(roles, id: \.0) { Text($0.1).tag($0.0) } }
                            .padding(12)
                        Divider1()
                        Picker("Mêmes réglages que", selection: $modelId) { ForEach(store.agents) { Text($0.name).tag(Optional($0.id)) } }
                            .padding(12)
                    }
                    .pickerStyle(.navigationLink)
                    .font(.inter(14))
                    .glassPanel(14)
                }
                .padding(16)
            }
            .pcScreen()
            .navigationTitle("Nouvel agent")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        guard let m = store.agent(modelId) else { return }
                        saving = true
                        Task {
                            let ok = await store.createAgent(name: name.trimmingCharacters(in: .whitespaces), role: role, mission: mission, model: m)
                            saving = false
                            if ok { dismiss() }
                        }
                    } label: { if saving { ProgressView() } else { Text("Créer").font(.inter(15, .semibold)) } }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || modelId == nil || saving)
                }
            }
            .onAppear { modelId = store.agents.first?.id }
        }
    }
}
