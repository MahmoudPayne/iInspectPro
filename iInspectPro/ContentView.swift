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
                        Label(l10n.t("الهوية", "Identity"), systemImage: "person.text.rectangle.fill")
                    }
                    .tag(0)

                BatteryBoardTabView()
                    .tabItem {
                        Label(l10n.t("البطارية", "Battery"), systemImage: "battery.100.bolt")
                    }
                    .tag(1)

                DisplayTouchTabView()
                    .tabItem {
                        Label(l10n.t("الشاشة", "Display"), systemImage: "iphone.gen3.radiowaves.left.and.right")
                    }
                    .tag(2)

                HardwareAntennaTabView()
                    .tabItem {
                        Label(l10n.t("الصوت والكاميرا", "Hardware"), systemImage: "waveform.and.mic")
                    }
                    .tag(3)

                ReportTabView()
                    .tabItem {
                        Label(l10n.t("التقرير", "Report"), systemImage: "doc.text.fill")
                    }
                    .tag(4)
            }
            .tint(ProTheme.neonCyan)
        }
        .background(ProTheme.backgroundGradient.ignoresSafeArea())
        .environment(\.layoutDirection, l10n.language.layoutDirection)
        .onChange(of: selectedTab) { _ in
            soundHaptics.playTap()
        }
    }

    private var topHeaderBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                NeonScoreRing(score: store.scorePercentage, size: 42)

                VStack(alignment: .leading, spacing: 2) {
                    Text("iInspect Pro")
                        .font(.headline.bold())
                        .foregroundStyle(ProTheme.neonAccentGradient)
                    Text(store.detectedSpec?.marketingName ?? store.hardwareIdentifier)
                        .font(.caption)
                        .foregroundColor(ProTheme.textSecondary)
                        .arabicSafeText()
                }

                Spacer()

                Button {
                    soundHaptics.toggleMute()
                } label: {
                    Image(systemName: soundHaptics.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.subheadline)
                        .foregroundColor(soundHaptics.isMuted ? ProTheme.danger : ProTheme.neonCyan)
                        .frame(width: 36, height: 32)
                        .background(ProTheme.elevated)
                        .clipShape(RoundedRectangle(cornerRadius: 9))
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
                        .clipShape(RoundedRectangle(cornerRadius: 9))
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
                        .foregroundColor(ProTheme.neonCyan)
                }
                ProgressView(value: store.progress)
                    .tint(ProTheme.neonCyan)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(ProTheme.bgTop.opacity(0.92))
        .overlay(
            Rectangle()
                .fill(ProTheme.border)
                .frame(height: 1),
            alignment: .bottom
        )
    }
}
