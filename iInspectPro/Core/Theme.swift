import SwiftUI

enum ProTheme {
    static let background = Color(red: 0.043, green: 0.055, blue: 0.078) // #0B0E14
    static let surface = Color(red: 0.078, green: 0.098, blue: 0.137)    // #141923
    static let elevated = Color(red: 0.110, green: 0.137, blue: 0.192)   // #1C2331
    static let border = Color(red: 0.149, green: 0.188, blue: 0.267)     // #263044

    static let accent = Color(red: 0.231, green: 0.510, blue: 0.965)     // #3B82F6
    static let success = Color(red: 0.063, green: 0.725, blue: 0.506)    // #10B981
    static let warning = Color(red: 0.961, green: 0.620, blue: 0.043)    // #F59E0B
    static let danger = Color(red: 0.937, green: 0.267, blue: 0.267)     // #EF4444

    static let textPrimary = Color(red: 0.973, green: 0.980, blue: 0.988) // #F8FAFC
    static let textSecondary = Color(red: 0.580, green: 0.639, blue: 0.722) // #94A3B8
}

struct ProCardModifier: ViewModifier {
    var borderColor: Color = ProTheme.border

    func body(content: Content) -> some View {
        content
            .padding(14)
            .background(ProTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(borderColor, lineWidth: 1)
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
        .background(status.color.opacity(0.14))
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(status.color.opacity(0.35), lineWidth: 0.8)
        )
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
            .background(color.opacity(configuration.isPressed ? 0.75 : 1.0))
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }
}

struct ProSecondaryButtonStyle: ButtonStyle {
    var color: Color = ProTheme.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundColor(color)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .padding(.horizontal, 14)
            .background(color.opacity(configuration.isPressed ? 0.22 : 0.12))
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(color.opacity(0.35), lineWidth: 1)
            )
    }
}
