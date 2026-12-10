import SwiftUI

struct TasksView: View {
    @EnvironmentObject var store: Store
    @State private var filter = "run"
    @State private var adding = false

    private let filters: [(String, String)] = [("run", "En cours"), ("val", "À valider"), ("done", "Finies"), ("all", "Toutes")]

    private func count(_ f: String) -> Int {
        f == "all" ? store.issues.count : store.issues.filter { $0.group == f }.count
    }

    private var shown: [Issue] {
        filter == "all" ? store.issues : store.issues.filter { $0.group == filter }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    HStack {
                        Text("Tâches").font(.system(size: 34, weight: .bold, design: .rounded))
                        Spacer()
                        Button { adding = true } label: {
                            Image(systemName: "plus").font(.system(size: 18, weight: .bold)).foregroundStyle(Color.ink)
                                .frame(width: 46, height: 46).glass(23, tint: Color.clip, interactive: true)
                        }
                    }
                    .padding(.top, 8)

                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(filters, id: \.0) { f in
                                Button { withAnimation(.snappy) { filter = f.0 } } label: {
                                    Text("\(f.1) · \(count(f.0))")
                                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                        .foregroundStyle(filter == f.0 ? Color.ink : .white)
                                        .padding(.horizontal, 16).frame(height: 40)
                                        .glass(20, tint: filter == f.0 ? Color.clip : nil, interactive: true)
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .scrollIndicators(.hidden)

                    VStack(spacing: 12) {
                        ForEach(shown) { card($0) }
                        if shown.isEmpty {
                            Text("Rien ici.").foregroundStyle(.white.opacity(0.6)).padding(.top, 40)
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
            .sheet(isPresented: $adding) { NewTaskSheet().presentationDetents([.medium]) }
        }
    }

    private func card(_ i: Issue) -> some View {
        let agent = store.agent(i.assigneeAgentId)
        let color: Color = i.status == "in_progress" ? .ok : i.status == "in_review" ? .warn : i.status == "blocked" ? .bad : .white.opacity(0.6)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(i.identifier ?? "").font(.system(.caption, design: .monospaced)).foregroundStyle(.white.opacity(0.55))
                Spacer()
                Text(i.statusLabel).font(.system(.caption, design: .monospaced, weight: .medium)).foregroundStyle(color)
            }
            Text(i.title ?? "Sans titre")
                .font(.system(.headline, design: .rounded, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                if let agent { AgentAvatar(name: agent.name, size: 28) }
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.14))
                        Capsule().fill(Color.clip).frame(width: g.size.width * i.progress)
                    }
                }
                .frame(height: 6)
                Text("\(Int(i.progress * 100)) %").font(.system(.caption, design: .monospaced)).foregroundStyle(.white.opacity(0.55))
            }
        }
        .padding(16)
        .glass(26)
    }
}

struct NewTaskSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var agentId = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Nouvelle tâche").font(.system(.title2, design: .rounded, weight: .bold))
            TextField("Que faut-il faire ?", text: $title)
                .textFieldStyle(.plain)
                .padding(.horizontal, 18).padding(.vertical, 14)
                .glass(22)
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(store.agents) { a in
                        Button { agentId = a.id } label: {
                            HStack(spacing: 8) {
                                AgentAvatar(name: a.name, size: 24)
                                Text(a.name).font(.system(.subheadline, design: .rounded, weight: .semibold))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12).frame(height: 42)
                            .glass(21, tint: agentId == a.id ? Color.clip.opacity(0.45) : nil, interactive: true)
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
            Button("Assigner") {
                let t = title.trimmingCharacters(in: .whitespaces)
                guard !t.isEmpty else { return }
                let a = store.agents.first { $0.id == agentId }
                Task { await store.createIssue(title: t, agent: a); dismiss() }
            }
            .buttonStyle(GlassButtonStyle(prominent: true))
            .frame(maxWidth: .infinity)
            Spacer(minLength: 0)
        }
        .padding(24)
        .background(Backdrop())
        .preferredColorScheme(.dark)
    }
}
