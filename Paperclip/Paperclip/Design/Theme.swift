import SwiftUI

// DA Paperclip : thème sombre neutre (comme l'interface web), Inter + Paper Mono,
// cartes plates à bordure fine, rayon 8, couleurs uniquement pour les statuts.

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
    static let pcBackground = Color(hex: 0x191919)
    static let pcSidebar = Color(hex: 0x202020)
    static let pcCard = Color(hex: 0x222222)
    static let pcMuted = Color(hex: 0x2A2A28)
    static let pcAccent = Color(hex: 0x30302E)
    static let pcBorder = Color(hex: 0x3A3A38)
    static let pcFg = Color(hex: 0xECECE8)
    static let pcMutedFg = Color(hex: 0xA5A5A0)
    static let pcDim = Color(hex: 0x6D6D6D)
    static let pcPrimary = Color(hex: 0xE5E5E5)
    static let pcPrimaryFg = Color(hex: 0x1A1A1A)

    static let stTodo = Color(hex: 0xFBBF24)      // amber-400
    static let stProgress = Color(hex: 0x60A5FA)  // blue-400
    static let stReview = Color(hex: 0xA78BFA)    // violet-400
    static let stBlocked = Color(hex: 0xF87171)   // red-400
    static let stDone = Color(hex: 0x4ADE80)      // green-400
    static let stIdle = Color(hex: 0x8A8A85)
    static let ask = Color(hex: 0x3B82F6)
}

extension Font {
    static func inter(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        let name: String
        switch weight {
        case .bold, .heavy, .black: name = "PCInter-Bold"
        case .semibold: name = "PCInter-SemiBold"
        case .medium: name = "PCInter-Medium"
        default: name = "PCInter-Regular"
        }
        return .custom(name, size: size)
    }
    static func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .custom(weight == .semibold || weight == .bold ? "PCMono-SemiBold" : "PCMono-Regular", size: size)
    }
}

// MARK: - Fond (le verre a besoin de matière à réfracter, en restant dans les gris Paperclip)

struct Backdrop: View {
    @State private var drift = false

    var body: some View {
        ZStack {
            Color.pcBackground
            orb(Color.white, 0.10, 320, -140, -300, 30, 26)
            orb(Color.stProgress, 0.16, 300, 170, -120, -26, 30)
            orb(Color.stReview, 0.13, 320, -120, 240, 24, -28)
            orb(Color.white, 0.07, 260, 150, 420, -20, -24)
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 12).repeatForever(autoreverses: true)) { drift = true }
        }
    }

    private func orb(_ c: Color, _ op: Double, _ size: CGFloat, _ x: CGFloat, _ y: CGFloat, _ dx: CGFloat, _ dy: CGFloat) -> some View {
        Circle()
            .fill(c.opacity(op))
            .frame(width: size, height: size)
            .blur(radius: 80)
            .offset(x: x + (drift ? dx : -dx), y: y + (drift ? dy : -dy))
    }
}

// MARK: - Liquid Glass (iOS 26), repli matériau sinon

struct GlassSurface<S: Shape>: ViewModifier {
    var shape: S
    var tint: Color?
    var interactive: Bool

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content.glassEffect(makeGlass(tint, interactive), in: shape)
        } else {
            fallback(content)
        }
        #else
        fallback(content)
        #endif
    }

    private func fallback(_ content: Content) -> some View {
        content
            .background(.ultraThinMaterial, in: shape)
            .background((tint ?? .clear).opacity(0.5), in: shape)
            .overlay(shape.stroke(LinearGradient(colors: [.white.opacity(0.28), .white.opacity(0.05)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1))
    }
}

#if compiler(>=6.2)
@available(iOS 26.0, *)
func makeGlass(_ tint: Color?, _ interactive: Bool) -> Glass {
    var g = Glass.regular
    if let tint { g = g.tint(tint) }
    if interactive { g = g.interactive() }
    return g
}
#endif

extension View {
    /// Panneau en verre (cartes, listes).
    func glassPanel(_ radius: CGFloat = 20, tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(GlassSurface(shape: RoundedRectangle(cornerRadius: radius, style: .continuous), tint: tint, interactive: interactive))
    }
    func glassCapsule(tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(GlassSurface(shape: Capsule(), tint: tint, interactive: interactive))
    }
    func glassCircle(tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(GlassSurface(shape: Circle(), tint: tint, interactive: interactive))
    }

    func card(_ padding: CGFloat = 16) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassPanel()
    }

    /// Fond de page : backdrop animé, barres système en verre natif.
    func pcScreen() -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(Backdrop())
            .toolbarColorScheme(.dark, for: .navigationBar)
    }
}

struct PCButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, ghost, danger }
    var kind: Kind = .primary
    var full = true

    func makeBody(configuration: Configuration) -> some View {
        let fg: Color = {
            switch kind {
            case .primary: return .pcPrimaryFg
            case .danger: return .stBlocked
            default: return .pcFg
            }
        }()
        let tint: Color? = {
            switch kind {
            case .primary: return .pcPrimary
            case .danger: return Color.stBlocked.opacity(0.22)
            case .secondary: return Color.white.opacity(0.08)
            case .ghost: return nil
            }
        }()
        return configuration.label
            .font(.inter(15, .semibold))
            .foregroundStyle(fg)
            .padding(.horizontal, 18)
            .frame(maxWidth: full ? .infinity : nil, minHeight: 46)
            .contentShape(Capsule())
            .glassCapsule(tint: tint, interactive: true)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct PCField: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.inter(15))
            .foregroundStyle(Color.pcFg)
            .padding(.horizontal, 16)
            .frame(height: 46)
            .glassCapsule(tint: Color.black.opacity(0.25))
    }
}

extension View { func pcField() -> some View { modifier(PCField()) } }

// MARK: - Logo (trombone du favicon Paperclip)

struct PaperclipShape: Shape {
    // Chemin de l'icône « paperclip » (viewBox 24x24) utilisée par Paperclip.
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 24
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * s, y: rect.minY + y * s) }
        var path = Path()
        path.move(to: p(16, 6))
        path.addLine(to: p(7.586, 14.586))
        path.addArc(center: p(9.0, 16.0), radius: 2 * s, startAngle: .degrees(225), endAngle: .degrees(45), clockwise: true)
        path.addLine(to: p(18.828, 8.828))
        path.addArc(center: p(16.0, 6.0), radius: 4 * s, startAngle: .degrees(45), endAngle: .degrees(225), clockwise: true)
        path.addLine(to: p(4.792, 11.757))
        path.addArc(center: p(9.0, 16.0), radius: 6 * s, startAngle: .degrees(225), endAngle: .degrees(45), clockwise: true)
        path.addLine(to: p(21.657, 11.657))
        return path
    }
}

struct PaperclipLogo: View {
    var size: CGFloat = 28
    var body: some View {
        PaperclipShape()
            .stroke(Color.pcFg, style: StrokeStyle(lineWidth: size / 12, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
    }
}

// MARK: - Statuts

enum TaskStatus {
    static func color(_ s: String?) -> Color {
        switch s ?? "" {
        case "todo": return .stTodo
        case "in_progress": return .stProgress
        case "in_review": return .stReview
        case "blocked": return .stBlocked
        case "done": return .stDone
        default: return .stIdle
        }
    }
}

/// Icône de statut façon Paperclip : cercle, demi-plein en cours, coché si terminé.
struct StatusIcon: View {
    let status: String?
    var size: CGFloat = 14

    var body: some View {
        let c = TaskStatus.color(status)
        ZStack {
            switch status ?? "" {
            case "done":
                Circle().fill(c)
                Image(systemName: "checkmark").font(.system(size: size * 0.55, weight: .heavy)).foregroundStyle(Color.pcBackground)
            case "cancelled":
                Circle().fill(c)
                Image(systemName: "xmark").font(.system(size: size * 0.5, weight: .heavy)).foregroundStyle(Color.pcBackground)
            case "in_progress":
                Circle().strokeBorder(c, lineWidth: 1.5)
                Circle().trim(from: 0, to: 0.5).fill(c).rotationEffect(.degrees(-90)).padding(size * 0.22)
            case "in_review":
                Circle().strokeBorder(c, lineWidth: 1.5)
                Circle().trim(from: 0, to: 0.75).fill(c).rotationEffect(.degrees(-90)).padding(size * 0.22)
            case "blocked":
                Circle().strokeBorder(c, lineWidth: 1.5)
                Rectangle().fill(c).frame(width: size * 0.5, height: 1.5)
            case "backlog":
                Circle().strokeBorder(c, style: StrokeStyle(lineWidth: 1.5, dash: [2, 2]))
            default:
                Circle().strokeBorder(c, lineWidth: 1.5)
            }
        }
        .frame(width: size, height: size)
    }
}

struct StatusBadge: View {
    let text: String
    let color: Color
    var body: some View {
        Text(text)
            .font(.inter(11, .medium))
            .foregroundStyle(color)
            .padding(.horizontal, 7).padding(.vertical, 2)
            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
    }
}

func agentStatusColor(_ s: String?) -> Color {
    switch s ?? "" {
    case "running": return .stProgress
    case "paused": return .stTodo
    case "error": return .stBlocked
    case "terminated": return .pcDim
    default: return .stDone
    }
}

struct AgentAvatar: View {
    let name: String
    var status: String? = nil
    var size: CGFloat = 32
    @State private var pulse = false

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Text(String(name.prefix(1)).uppercased())
                .font(.inter(size * 0.42, .semibold))
                .foregroundStyle(Color.pcFg)
                .frame(width: size, height: size)
                .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
            if let status {
                Circle().fill(agentStatusColor(status))
                    .frame(width: size * 0.3, height: size * 0.3)
                    .overlay(Circle().strokeBorder(Color.pcBackground, lineWidth: 2))
                    .opacity(status == "running" && pulse ? 0.45 : 1)
                    .offset(x: 2, y: 2)
                    .onAppear {
                        if status == "running" {
                            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { pulse = true }
                        }
                    }
            }
        }
    }
}

struct SectionLabel: View {
    let text: String
    var trailing: String? = nil
    var body: some View {
        HStack {
            Text(text.uppercased()).font(.mono(11, .semibold)).tracking(0.6).foregroundStyle(Color.pcMutedFg)
            Spacer()
            if let trailing { Text(trailing).font(.mono(11)).foregroundStyle(Color.pcDim) }
        }
    }
}

struct Divider1: View {
    var body: some View { Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1) }
}

func euros(_ cents: Double?) -> String {
    let v = (cents ?? 0) / 100
    return v.formatted(.currency(code: "USD").precision(.fractionLength(v < 100 ? 2 : 0)))
}

func relativeDate(_ iso: String?) -> String? {
    guard let iso else { return nil }
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    let d = f.date(from: iso) ?? ISO8601DateFormatter().date(from: iso)
    guard let d else { return nil }
    let r = RelativeDateTimeFormatter()
    r.locale = Locale(identifier: "fr_FR")
    r.unitsStyle = .abbreviated
    return r.localizedString(for: d, relativeTo: Date())
}
