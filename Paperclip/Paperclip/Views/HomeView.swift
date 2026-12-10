import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: Store

    private var spent: Double { store.dashboard?.costs?.monthSpendCents ?? store.company?.spentMonthlyCents ?? 0 }
    private var budget: Double { store.dashboard?.costs?.monthBudgetCents ?? store.company?.budgetMonthlyCents ?? 0 }
    private var ratio: Double { budget > 0 ? min(spent / budget, 1) : 0 }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    header
                    hero
                    stats
                    if !store.pendingApprovals.isEmpty { approvals }
                    activity
                    if let e = store.error {
                        Text(e).font(.footnote).foregroundStyle(Color.warn).multilineTextAlignment(.center)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
            .scrollIndicators(.hidden)
            .background(Backdrop())
            .refreshable { await store.refresh() }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "paperclip")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Color.ink)
                .frame(width: 40, height: 40)
                .glass(14, tint: Color.clip, interactive: false)
            Text("Paperclip")
                .font(.system(.title2, design: .rounded, weight: .bold))
            Spacer()
            HStack(spacing: 7) {
                Circle().fill(store.error == nil ? Color.ok : Color.warn).frame(width: 8, height: 8)
                Text(store.demo ? "démo" : "en ligne")
                    .font(.system(.caption, design: .monospaced, weight: .medium))
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .glass(100)
        }
        .padding(.top, 8)
    }

    private var hero: some View {
        HStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                Text("TA SOCIÉTÉ")
                    .font(.system(.caption, design: .monospaced, weight: .medium))
                    .tracking(1).foregroundStyle(.white.opacity(0.6))
                Text(store.company?.name ?? "Paperclip")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .lineLimit(2).minimumScaleFactor(0.7)
                Text("\(Int((store.dashboard?.agents?.running ?? Double(store.agents.filter { $0.isRunning }.count)))) agents au travail")
                    .font(.subheadline).foregroundStyle(.white.opacity(0.7))
            }
            Spacer(minLength: 0)
            ZStack {
                Circle().stroke(.white.opacity(0.14), lineWidth: 10)
                Circle().trim(from: 0, to: ratio)
                    .stroke(Color.clip, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text(euros(spent)).font(.system(.callout, design: .rounded, weight: .bold))
                    Text("/ \(euros(budget))").font(.system(size: 10, design: .monospaced)).foregroundStyle(.white.opacity(0.6))
                }
            }
            .frame(width: 96, height: 96)
        }
        .padding(20)
        .glass(32)
    }

    private var stats: some View {
        HStack(spacing: 12) {
            stat("\(Int(store.dashboard?.agents?.active ?? Double(store.agents.count)))", "agents actifs", .white)
            stat("\(Int((store.dashboard?.tasks?.open ?? 0) + (store.dashboard?.tasks?.inProgress ?? 0)))", "tâches en cours", .white)
            stat("\(store.pendingApprovals.count)", "à valider", Color.warn)
        }
    }

    private func stat(_ value: String, _ label: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(color)
            Text(label).font(.caption).foregroundStyle(.white.opacity(0.65)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .glass(22)
    }

    private var approvals: some View {
        VStack(spacing: 12) {
            SectionLabel(text: "À valider")
            ForEach(store.pendingApprovals) { a in
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        AgentAvatar(name: store.agent(a.requestedByAgentId)?.name ?? "?", size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(a.title).font(.system(.body, design: .rounded, weight: .bold))
                            Text(a.detail ?? a.kind).font(.footnote).foregroundStyle(.white.opacity(0.7))
                        }
                        Spacer(minLength: 0)
                    }
                    HStack(spacing: 10) {
                        Button("Refuser") { Task { await store.decide(a, approve: false) } }
                            .buttonStyle(GlassButtonStyle())
                        Button("Approuver") { Task { await store.decide(a, approve: true) } }
                            .buttonStyle(GlassButtonStyle(prominent: true))
                    }
                }
                .padding(16)
                .glass(26, tint: Color.warn.opacity(0.28))
            }
        }
    }

    private var activity: some View {
        VStack(spacing: 10) {
            SectionLabel(text: "En ce moment")
            VStack(spacing: 0) {
                let rows = Array(store.agents.prefix(4).enumerated())
                ForEach(rows, id: \.element.id) { idx, a in
                    HStack(spacing: 12) {
                        AgentAvatar(name: a.name, size: 36)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(a.name).font(.system(.subheadline, design: .rounded, weight: .semibold))
                            Text(a.subtitle).font(.caption).foregroundStyle(.white.opacity(0.6)).lineLimit(1)
                        }
                        Spacer()
                        Text(a.statusLabel)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(a.isRunning ? Color.ok : .white.opacity(0.55))
                    }
                    .padding(.vertical, 10)
                    if idx < rows.count - 1 { Divider().overlay(.white.opacity(0.1)) }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 6)
            .glass(26)
        }
    }
}
