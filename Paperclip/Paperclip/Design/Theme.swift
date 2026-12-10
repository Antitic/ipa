import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
    static let clip = Color(hex: 0xD4FF3F)
    static let ink = Color(hex: 0x0F1013)
    static let ok = Color(hex: 0x58E0A5)
    static let warn = Color(hex: 0xFFC53D)
    static let bad = Color(hex: 0xFF6B6B)
}

// MARK: - Fond coloré (le verre a besoin de quelque chose à réfracter)

struct Backdrop: View {
    @State private var drift = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x060813), Color(hex: 0x0D1530), Color(hex: 0x16102E)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            orb(.clip, 300, 0.40, -130, -290, 26, 34)
            orb(Color(hex: 0x7C5CFF), 340, 0.50, 150, -80, -30, 24)
            orb(Color(hex: 0x1FD1C6), 300, 0.38, -110, 260, 30, -26)
            orb(Color(hex: 0xFF6B8A), 240, 0.34, 140, 380, -22, -30)
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 9).repeatForever(autoreverses: true)) { drift = true }
        }
    }

    private func orb(_ c: Color, _ size: CGFloat, _ op: Double, _ x: CGFloat, _ y: CGFloat, _ dx: CGFloat, _ dy: CGFloat) -> some View {
        Circle()
            .fill(c.opacity(op))
            .frame(width: size, height: size)
            .blur(radius: 70)
            .offset(x: x + (drift ? dx : -dx), y: y + (drift ? dy : -dy))
    }
}

// MARK: - Liquid Glass (iOS 26) avec repli sur les matériaux

struct GlassModifier: ViewModifier {
    var radius: CGFloat
    var tint: Color?
    var interactive: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content.glassEffect(makeGlass(tint: tint, interactive: interactive), in: shape)
        } else {
            fallback(content, shape)
        }
        #else
        fallback(content, shape)
        #endif
    }

    private func fallback(_ content: Content, _ shape: RoundedRectangle) -> some View {
        content
            .background(.ultraThinMaterial, in: shape)
            .background((tint ?? .clear).opacity(0.55), in: shape)
            .overlay(
                shape.strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.40), .white.opacity(0.04)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.25), radius: 14, y: 8)
    }
}

#if compiler(>=6.2)
@available(iOS 26.0, *)
private func makeGlass(tint: Color?, interactive: Bool) -> Glass {
    var g = Glass.regular
    if let tint { g = g.tint(tint) }
    if interactive { g = g.interactive() }
    return g
}
#endif

extension View {
    func glass(_ radius: CGFloat = 24, tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(GlassModifier(radius: radius, tint: tint, interactive: interactive))
    }
}

struct GlassButtonStyle: ButtonStyle {
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, design: .rounded, weight: .semibold))
            .foregroundStyle(prominent ? Color.ink : Color.white)
            .padding(.horizontal, 20)
            .frame(minHeight: 48)
            .glass(24, tint: prominent ? Color.clip : nil, interactive: true)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

// MARK: - Petits composants

func agentColor(_ name: String) -> Color {
    let palette: [Color] = [Color(hex: 0xFF7A59), Color(hex: 0x5CC8FF), Color(hex: 0xFFC53D),
                            Color(hex: 0xA78BFA), Color(hex: 0x58E0A5), Color(hex: 0xFF8AD1)]
    let sum = name.unicodeScalars.reduce(0) { $0 + Int($1.value) }
    return palette[sum % palette.count]
}

struct AgentAvatar: View {
    let name: String
    var size: CGFloat = 44

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.32, style: .continuous)
        Text(String(name.prefix(1)).uppercased())
            .font(.system(size: size * 0.44, weight: .bold, design: .rounded))
            .foregroundStyle(Color.ink)
            .frame(width: size, height: size)
            .background(agentColor(name).gradient, in: shape)
            .overlay(shape.strokeBorder(.white.opacity(0.45), lineWidth: 1))
    }
}

struct Pill: View {
    let text: String
    var color: Color = .white

    var body: some View {
        Text(text)
            .font(.system(.caption, design: .monospaced, weight: .medium))
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .glass(100)
    }
}

struct SectionLabel: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(.system(.caption, design: .monospaced, weight: .medium))
            .tracking(1)
            .foregroundStyle(.white.opacity(0.6))
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

func euros(_ cents: Double?) -> String {
    let v = (cents ?? 0) / 100
    let s = String(format: v < 10 ? "%.2f" : "%.0f", v).replacingOccurrences(of: ".", with: ",")
    return s + " €"
}
