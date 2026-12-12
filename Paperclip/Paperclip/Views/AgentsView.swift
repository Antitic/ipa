import SwiftUI

struct AgentsView: View {
    @EnvironmentObject var store: Store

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
                    .background(Color.pcCard, in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.pcBorder))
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

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Parle directement à un agent. Il répond dès qu'il se réveille.")
                        .font(.inter(13)).foregroundStyle(Color.pcMutedFg)
                    VStack(spacing: 0) {
                        ForEach(Array(store.agents.enumerated()), id: \.element.id) { i, a in
                            NavigationLink { ChatView(agent: a) } label: { row(a) }
                            if i < store.agents.count - 1 { Divider1().padding(.leading, 62) }
                        }
                    }
                    .background(Color.pcCard, in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.pcBorder))
                }
                .padding(16)
            }
            .refreshable { await store.refresh() }
            .pcScreen()
            .navigationTitle("Chats")
            .navigationDestination(isPresented: $openChat) {
                if let a = store.agents.first(where: { $0.name == "Infra" }) ?? store.agents.first { ChatView(agent: a) }
            }
        }
    }

    private func row(_ a: Agent) -> some View {
        let chat = store.chat(for: a)
        return HStack(spacing: 12) {
            AgentAvatar(name: a.name, status: a.status, size: 36)
            VStack(alignment: .leading, spacing: 3) {
                Text(a.name).font(.inter(15, .medium)).foregroundStyle(Color.pcFg)
                Text(chat?.title.flatMap { $0.hasPrefix("Chat with") ? nil : $0 } ?? (chat == nil ? "Démarrer une conversation" : a.subtitle))
                    .font(.inter(12)).foregroundStyle(Color.pcMutedFg).lineLimit(1)
            }
            Spacer()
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
                    if let e = model.error { ErrorBanner(text: e) }
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: model.messages.count) { _, _ in
                if let id = model.messages.last?.id { withAnimation { proxy.scrollTo(id, anchor: .bottom) } }
            }
            .onChange(of: model.typing) { _, t in
                if t { withAnimation { proxy.scrollTo("typing", anchor: .bottom) } }
            }
        }
        .safeAreaInset(edge: .bottom) {
            Composer(text: $draft, placeholder: "Message à \(agent.name)…", sending: sending) {
                let t = draft
                draft = ""
                sending = true
                Task {
                    await model.send(t, store)
                    sending = false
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
                        Text(agent.name).font(.inter(14, .semibold)).foregroundStyle(Color.pcFg)
                        Text(agent.statusLabel).font(.inter(11)).foregroundStyle(agentStatusColor(agent.status))
                    }
                }
            }
        }
        .task {
            await model.reload(store)
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                await model.reload(store)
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
                    .background(Color.pcAccent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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
        .background(Color.pcCard, in: RoundedRectangle(cornerRadius: 12))
        .onAppear { on = true }
    }
}
