import SwiftUI

struct ContentView: View {
    @EnvironmentObject var store: InspectionStore
    @EnvironmentObject var l10n: LocalizationManager
    @EnvironmentObject var soundHaptics: SoundHapticsManager

    @State private var selectedTab = 0

    var body: some View {
        VStack(spacing: 0) {
            topHeaderBar

            TabView(selection: $selectedTab) {
                IdentityTabView()
                    .tabItem {
                        Label(l10n.t("الهوية والضريبة", "Identity"), systemImage: "person.text.rectangle.fill")
                    }
                    .tag(0)

                BatteryBoardTabView()
                    .tabItem {
                        Label(l10n.t("البطارية والبوردة", "Battery & Board"), systemImage: "battery.100.bolt")
                    }
                    .tag(1)

                DisplayTouchTabView()
                    .tabItem {
                        Label(l10n.t("الشاشة واللمس", "Display & Touch"), systemImage: "iphone.gen3.radiowaves.left.and.right")
                    }
                    .tag(2)

                ReportTabView()
                    .tabItem {
                        Label(l10n.t("التقرير والـ PDF", "Report & PDF"), systemImage: "doc.text.fill")
                    }
                    .tag(3)
            }
            .tint(ProTheme.accent)
        }
        .background(ProTheme.background.ignoresSafeArea())
        .environment(\.layoutDirection, l10n.language.layoutDirection)
        .onChange(of: selectedTab) { _ in
            soundHaptics.playTap()
        }
    }

    private var topHeaderBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("iInspect Pro")
                        .font(.headline.bold())
                        .foregroundColor(ProTheme.textPrimary)
                    Text(store.detectedSpec?.marketingName ?? store.hardwareIdentifier)
                        .font(.caption)
                        .foregroundColor(ProTheme.accent)
                        .arabicSafeText()
                }

                Spacer()

                Button {
                    soundHaptics.toggleMute()
                } label: {
                    Image(systemName: soundHaptics.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.subheadline)
                        .foregroundColor(soundHaptics.isMuted ? ProTheme.danger : ProTheme.textPrimary)
                        .frame(width: 36, height: 32)
                        .background(ProTheme.elevated)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }

                Button {
                    soundHaptics.playTap()
                    l10n.toggle()
                } label: {
                    Text(l10n.language.toggleLabel)
                        .font(.caption.bold())
                        .foregroundColor(ProTheme.textPrimary)
                        .padding(.horizontal, 10)
                        .frame(height: 32)
                        .background(ProTheme.elevated)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }

            VStack(spacing: 4) {
                HStack {
                    Text(l10n.t("تقدم الفحص الشامل", "Inspection Progress"))
                        .font(.caption2)
                        .foregroundColor(ProTheme.textSecondary)
                    Spacer()
                    Text("\(store.completedCount)/\(store.totalCount) (\(Int(store.progress * 100))%)")
                        .font(.caption2.monospacedDigit().bold())
                        .foregroundColor(ProTheme.textPrimary)
                }
                ProgressView(value: store.progress)
                    .tint(ProTheme.success)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(ProTheme.surface)
        .overlay(
            Rectangle()
                .fill(ProTheme.border)
                .frame(height: 1),
            alignment: .bottom
        )
    }
}
