import SwiftUI

enum ProTheme {
    // Deep Dark Neon Gradient (#070B14 -> #0D1526)
    static let bgTop = Color(red: 0.027, green: 0.043, blue: 0.078)       // #070B14
    static let bgBottom = Color(red: 0.051, green: 0.082, blue: 0.149)    // #0D1526
    static let background = bgTop

    static let surface = Color(red: 0.075, green: 0.110, blue: 0.188).opacity(0.78)
    static let elevated = Color(red: 0.106, green: 0.153, blue: 0.255).opacity(0.85)
    static let border = Color(red: 0.220, green: 0.345, blue: 0.545).opacity(0.38)

    // Neon Accents
    static let neonCyan = Color(red: 0.133, green: 0.827, blue: 0.933)    // #22D3EE
    static let neonPurple = Color(red: 0.655, green: 0.545, blue: 0.980)  // #A78BFA
    static let accent = Color(red: 0.231, green: 0.510, blue: 0.965)      // #3B82F6
    static let success = Color(red: 0.063, green: 0.725, blue: 0.506)     // #10B981
    static let warning = Color(red: 0.961, green: 0.620, blue: 0.043)     // #F59E0B
    static let danger = Color(red: 0.937, green: 0.267, blue: 0.267)      // #EF4444

    static let textPrimary = Color(red: 0.973, green: 0.980, blue: 0.988) // #F8FAFC
    static let textSecondary = Color(red: 0.580, green: 0.655, blue: 0.765)

    static var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [bgTop, bgBottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var neonAccentGradient: LinearGradient {
        LinearGradient(
            colors: [neonCyan, accent, neonPurple],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
}

struct ProCardModifier: ViewModifier {
    var borderColor: Color = ProTheme.border

    func body(content: Content) -> some View {
        content
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(ProTheme.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(
                                LinearGradient(
                                    colors: [borderColor.opacity(0.9), borderColor.opacity(0.25)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    )
            )
    }
}

extension View {
    func proCard(borderColor: Color = ProTheme.border) -> some View {
        modifier(ProCardModifier(borderColor: borderColor))
    }

    func arabicSafeText(minScale: CGFloat = 0.75) -> some View {
        self
            .minimumScaleFactor(minScale)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
    }

    func proTabScrollContent() -> some View {
        self
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 96)
    }
}

struct ProStatusBadge: View {
    let status: TestStatus
    let isArabic: Bool

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: status.iconName)
                .font(.caption2.weight(.bold))
            Text(isArabic ? status.titleAR : status.titleEN)
                .font(.caption2.weight(.semibold))
                .minimumScaleFactor(0.75)
                .lineLimit(1)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .foregroundColor(status.color)
        .background(status.color.opacity(0.16))
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(status.color.opacity(0.45), lineWidth: 0.8)
        )
    }
}

struct NeonScoreRing: View {
    let score: Int
    let size: CGFloat

    private var ringColor: Color {
        if score >= 85 { return ProTheme.success }
        if score >= 60 { return ProTheme.warning }
        return ProTheme.neonCyan
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(ProTheme.elevated, lineWidth: max(4, size * 0.12))
            Circle()
                .trim(from: 0, to: CGFloat(max(0, min(100, score))) / 100.0)
                .stroke(
                    LinearGradient(
                        colors: [ProTheme.neonCyan, ringColor],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    style: StrokeStyle(lineWidth: max(4, size * 0.12), lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            Text("\(score)%")
                .font(.system(size: size * 0.27, weight: .bold, design: .rounded))
                .foregroundColor(ProTheme.textPrimary)
                .minimumScaleFactor(0.7)
        }
        .frame(width: size, height: size)
    }
}

struct ProPrimaryButtonStyle: ButtonStyle {
    var color: Color = ProTheme.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
            .background(
                LinearGradient(
                    colors: [color, color.opacity(0.75)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .opacity(configuration.isPressed ? 0.72 : 1.0)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.white.opacity(0.18), lineWidth: 0.8)
            )
    }
}

struct ProSecondaryButtonStyle: ButtonStyle {
    var color: Color = ProTheme.neonCyan

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundColor(color)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .padding(.horizontal, 14)
            .background(color.opacity(configuration.isPressed ? 0.24 : 0.12))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(color.opacity(0.42), lineWidth: 1)
            )
    }
}
