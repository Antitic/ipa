import SwiftUI

struct AgentsView: View {
    @EnvironmentObject var store: Store
    @State private var path: [Agent] = []

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 18) {
                    HStack {
                        Text("Agents").font(.system(size: 34, weight: .bold, design: .rounded))
                        Spacer()
                    }
                    .padding(.top, 8)
                    orgChart
                    VStack(spacing: 12) {
                        ForEach(store.agents) { a in
                            NavigationLink(value: a) { row(a) }.buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
            .scrollIndicators(.hidden)
            .background(Backdrop())
            .refreshable { await store.refresh() }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Agent.self) { ChatView(agent: $0) }
            .onAppear {
                if UserDefaults.standard.bool(forKey: "chat"), path.isEmpty {
                    let a = store.agents.first { $0.name == "Infra" } ?? store.agents.first
                    if let a { path = [a] }
                }
            }
        }
    }

    private var orgChart: some View {
        let boss = store.agents.first { $0.reportsTo == nil } ?? store.agents.first
        let team = store.agents.filter { $0.id != boss?.id }
        return VStack(spacing: 0) {
            SectionLabel(text: "Organigramme").padding(.bottom, 14)
            if let boss {
                node(boss, big: true)
                if !team.isEmpty {
                    Rectangle().fill(.white.opacity(0.25)).frame(width: 2, height: 16)
                    HStack(alignment: .top, spacing: 16) {
                        ForEach(team.prefix(4)) { a in node(a, big: false) }
                    }
                    .padding(.top, 0)
                    .overlay(alignment: .top) {
                        Rectangle().fill(.white.opacity(0.25)).frame(height: 2).padding(.horizontal, 30)
                    }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .glass(28)
    }

    private func node(_ a: Agent, big: Bool) -> some View {
        VStack(spacing: 6) {
            if !big { Rectangle().fill(.white.opacity(0.25)).frame(width: 2, height: 14) }
            AgentAvatar(name: a.name, size: big ? 52 : 44)
            Text(a.name).font(.system(.caption, design: .rounded, weight: .semibold)).lineLimit(1)
        }
    }

    private func row(_ a: Agent) -> some View {
        HStack(spacing: 14) {
            AgentAvatar(name: a.name, size: 48)
            VStack(alignment: .leading, spacing: 3) {
                Text(a.name).font(.system(.headline, design: .rounded, weight: .bold))
                Text(a.subtitle).font(.footnote).foregroundStyle(.white.opacity(0.65)).lineLimit(1)
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 4) {
                Text(a.statusLabel)
                    .font(.system(.caption, design: .monospaced, weight: .medium))
                    .foregroundStyle(a.isRunning ? Color.ok : a.isPaused ? Color.warn : .white.opacity(0.6))
                Text(euros(a.spentMonthlyCents))
                    .font(.system(.caption, design: .monospaced)).foregroundStyle(.white.opacity(0.55))
            }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.white.opacity(0.4))
        }
        .padding(14)
        .glass(26, interactive: true)
    }
}

struct ChatView: View {
    @EnvironmentObject var store: Store
    @StateObject private var model: ChatModel
    @State private var text = ""
    @FocusState private var focused: Bool

    init(agent: Agent) { _model = StateObject(wrappedValue: ChatModel(agent: agent)) }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(model.messages) { m in bubble(m).id(m.id) }
                    if model.typing {
                        HStack { Text("…").font(.title3.weight(.bold)).padding(.horizontal, 18).padding(.vertical, 8).glass(22); Spacer() }.id("typing")
                    }
                    if model.messages.isEmpty && !store.demo {
                        Text("Écris à \(model.agent.name). La réponse arrive quand l'agent se réveille (quelques instants).")
                            .font(.footnote).foregroundStyle(.white.opacity(0.6)).multilineTextAlignment(.center).padding(.top, 40)
                    }
                }
                .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)
            .onChange(of: model.messages.count) { _, _ in
                withAnimation { proxy.scrollTo(model.messages.last?.id, anchor: .bottom) }
            }
        }
        .background(Backdrop())
        .safeAreaInset(edge: .bottom) { inputBar }
        .navigationTitle(model.agent.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                HStack(spacing: 10) {
                    AgentAvatar(name: model.agent.name, size: 30)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(model.agent.name).font(.system(.subheadline, design: .rounded, weight: .bold))
                        Text(model.agent.statusLabel).font(.caption2).foregroundStyle(model.agent.isRunning ? Color.ok : .white.opacity(0.6))
                    }
                }
            }
        }
        .task {
            await model.reload(store)
            while !Task.isCancelled && !store.demo {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                let before = model.messages.count
                await model.reload(store)
                if model.messages.count > before, model.messages.last?.mine == false { model.typing = false }
            }
        }
    }

    @ViewBuilder
    private func bubble(_ m: ChatMessage) -> some View {
        if let card = m.card {
            VStack(alignment: .leading, spacing: 10) {
                Text(card.first ?? "").font(.system(.caption, design: .monospaced, weight: .medium)).foregroundStyle(Color.clip)
                ForEach(Array(card.dropFirst().enumerated()), id: \.offset) { _, line in
                    HStack(spacing: 10) {
                        Image(systemName: line.hasPrefix("✓") ? "checkmark.circle.fill" : "circle.dotted")
                            .foregroundStyle(line.hasPrefix("✓") ? Color.ok : Color.clip)
                        Text(line.replacingOccurrences(of: "✓ ", with: "").replacingOccurrences(of: "… ", with: ""))
                            .font(.subheadline)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: 300, alignment: .leading)
            .glass(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack {
                if m.mine { Spacer(minLength: 50) }
                Text(m.text)
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(m.mine ? Color.ink : .white)
                    .padding(.horizontal, 16).padding(.vertical, 11)
                    .glass(22, tint: m.mine ? Color.clip : nil)
                if !m.mine { Spacer(minLength: 50) }
            }
        }
    }

    private var inputBar: some View {
        HStack(spacing: 10) {
            TextField("Écris à \(model.agent.name)…", text: $text, axis: .vertical)
                .textFieldStyle(.plain)
                .focused($focused)
                .lineLimit(1...4)
                .padding(.horizontal, 18).padding(.vertical, 13)
                .glass(26)
            Button {
                let t = text
                text = ""
                Task { await model.send(t, store) }
            } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Color.ink)
                    .frame(width: 50, height: 50)
                    .glass(25, tint: Color.clip, interactive: true)
            }
            .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 6)
    }
}
