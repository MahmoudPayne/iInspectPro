import SwiftUI

struct DisplayTouchTabView: View {
    @EnvironmentObject var store: InspectionStore
    @EnvironmentObject var l10n: LocalizationManager
    @EnvironmentObject var soundHaptics: SoundHapticsManager

    @StateObject private var vm = DisplayTouchViewModel()
    @State private var showLockScreenSheet = false
    @State private var showOLEDColorsSheet = false
    @State private var showTouchGridSheet = false
    @State private var showGhostTouchSheet = false

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                refreshRateCard
                lockScreenHapticCard
                oledColorsCard
                touchGridCard
                ghostTouchCard
                proximitySensorCard
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(ProTheme.background)
        .onDisappear {
            vm.cleanupAll()
        }
        .fullScreenCover(isPresented: $showLockScreenSheet) {
            LockScreenHapticSheet()
        }
        .fullScreenCover(isPresented: $showOLEDColorsSheet) {
            OLEDColorsSheet(vm: vm)
        }
        .fullScreenCover(isPresented: $showTouchGridSheet) {
            TouchGridSheet()
        }
        .fullScreenCover(isPresented: $showGhostTouchSheet) {
            GhostTouchSheet()
        }
    }

    // MARK: - 1. Refresh Rate (CADisplayLink)
    private var refreshRateCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(l10n.t("قياس التردد الحقيقي (CADisplayLink)", "Refresh Rate (CADisplayLink)"), systemImage: "gauge.with.dots.needle.67percent")
                    .font(.headline)
                    .foregroundColor(ProTheme.textPrimary)
                    .arabicSafeText()
                Spacer()
                ProStatusBadge(status: store.record(for: .refreshRate).status, isArabic: l10n.isArabic)
            }

            if vm.isMeasuringHz {
                HStack {
                    Text("\(vm.currentMeasuredHz) Hz")
                        .font(.title2.monospacedDigit().bold())
                        .foregroundColor(ProTheme.accent)
                    Spacer()
                    Text(vm.hzRemainingText)
                        .font(.title3.monospacedDigit())
                        .foregroundColor(ProTheme.warning)
                }
            } else {
                Text(l10n.isArabic ? store.record(for: .refreshRate).summaryAR : store.record(for: .refreshRate).summaryEN)
                    .font(.caption)
                    .foregroundColor(vm.hzWarningAlert ? ProTheme.danger : ProTheme.textSecondary)
                    .arabicSafeText()
            }

            Button {
                vm.startRefreshRateTest(store: store, soundHaptics: soundHaptics)
            } label: {
                Text(vm.isMeasuringHz ? l10n.t("جاري القياس...", "Measuring...") : l10n.t("فحص التردد (5 ثواني)", "Measure Hz (5s)"))
            }
            .buttonStyle(ProPrimaryButtonStyle(color: ProTheme.accent))
            .disabled(vm.isMeasuringHz)
        }
        .proCard(borderColor: vm.hzWarningAlert ? ProTheme.danger : ProTheme.border)
    }

    // MARK: - 2. Lock Screen Haptic Touch
    private var lockScreenHapticCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(l10n.t("الضغط المطوّل وزوايا القفل (15ث)", "Lock Screen Haptic Touch (15s)"), systemImage: "hand.tap.fill")
                    .font(.headline)
                    .foregroundColor(ProTheme.textPrimary)
                    .arabicSafeText()
                Spacer()
                ProStatusBadge(status: store.record(for: .lockScreenHaptic).status, isArabic: l10n.isArabic)
            }
            Text(l10n.isArabic ? store.record(for: .lockScreenHaptic).summaryAR : store.record(for: .lockScreenHaptic).summaryEN)
                .font(.caption)
                .foregroundColor(ProTheme.textSecondary)
                .arabicSafeText()
            Button {
                soundHaptics.playTap()
                showLockScreenSheet = true
            } label: {
                Text(l10n.t("فتح اختبار زوايا شاشة القفل", "Open Lock Screen Corners Test"))
            }
            .buttonStyle(ProSecondaryButtonStyle(color: ProTheme.accent))
        }
        .proCard()
    }

    // MARK: - 3. OLED & Colors
    private var oledColorsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(l10n.t("الألوان والتطبيع والـ OLED", "OLED, Colors & Burn-in"), systemImage: "paintpalette.fill")
                    .font(.headline)
                    .foregroundColor(ProTheme.textPrimary)
                    .arabicSafeText()
                Spacer()
                ProStatusBadge(status: store.record(for: .oledColors).status, isArabic: l10n.isArabic)
            }
            Text(l10n.isArabic ? store.record(for: .oledColors).summaryAR : store.record(for: .oledColors).summaryEN)
                .font(.caption)
                .foregroundColor(ProTheme.textSecondary)
                .arabicSafeText()
            Button {
                soundHaptics.playTap()
                showOLEDColorsSheet = true
            } label: {
                Text(l10n.t("بدء اختبار الألوان والسطوع 100%", "Start Colors & 100% Black Test"))
            }
            .buttonStyle(ProSecondaryButtonStyle(color: ProTheme.accent))
        }
        .proCard()
    }

    // MARK: - 4. Touch Grid
    private var touchGridCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(l10n.t("شبكة اللمس الكاملة (15ث)", "Full Touch Grid (15s)"), systemImage: "square.grid.3x3.fill")
                    .font(.headline)
                    .foregroundColor(ProTheme.textPrimary)
                    .arabicSafeText()
                Spacer()
                ProStatusBadge(status: store.record(for: .touchGrid).status, isArabic: l10n.isArabic)
            }
            Text(l10n.isArabic ? store.record(for: .touchGrid).summaryAR : store.record(for: .touchGrid).summaryEN)
                .font(.caption)
                .foregroundColor(ProTheme.textSecondary)
                .arabicSafeText()
            Button {
                soundHaptics.playTap()
                showTouchGridSheet = true
            } label: {
                Text(l10n.t("بدء اختبار شبكة اللمس", "Start Touch Grid"))
            }
            .buttonStyle(ProSecondaryButtonStyle(color: ProTheme.success))
        }
        .proCard()
    }

    // MARK: - 5. Ghost Touch
    private var ghostTouchCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(l10n.t("اختبار اللمس الوهمي (10ث)", "Ghost Touch Test (10s)"), systemImage: "exclamationmark.bubble.fill")
                    .font(.headline)
                    .foregroundColor(ProTheme.textPrimary)
                    .arabicSafeText()
                Spacer()
                ProStatusBadge(status: store.record(for: .ghostTouch).status, isArabic: l10n.isArabic)
            }
            Text(l10n.isArabic ? store.record(for: .ghostTouch).summaryAR : store.record(for: .ghostTouch).summaryEN)
                .font(.caption)
                .foregroundColor(ProTheme.textSecondary)
                .arabicSafeText()
            Button {
                soundHaptics.playTap()
                showGhostTouchSheet = true
            } label: {
                Text(l10n.t("بدء اختبار اللمس الوهمي", "Start Ghost Touch Test"))
            }
            .buttonStyle(ProSecondaryButtonStyle(color: ProTheme.warning))
        }
        .proCard()
    }

    // MARK: - 6. Proximity Sensor
    private var proximitySensorCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(l10n.t("حساس المكالمات (10ث)", "Proximity Sensor (10s)"), systemImage: "ear.fill")
                    .font(.headline)
                    .foregroundColor(ProTheme.textPrimary)
                    .arabicSafeText()
                Spacer()
                ProStatusBadge(status: store.record(for: .proximitySensor).status, isArabic: l10n.isArabic)
            }

            if vm.isProximityRunning {
                HStack {
                    Text(vm.proximityRemainingText)
                        .font(.title3.monospacedDigit().bold())
                        .foregroundColor(ProTheme.accent)
                    Spacer()
                    Text("\(l10n.t("مرر يدك أعلى الشاشة", "Cover top sensor")): \(vm.proximityTriggeredCount)")
                        .font(.caption)
                        .foregroundColor(ProTheme.textSecondary)
                        .arabicSafeText()
                }
            } else {
                Text(l10n.isArabic ? store.record(for: .proximitySensor).summaryAR : store.record(for: .proximitySensor).summaryEN)
                    .font(.caption)
                    .foregroundColor(ProTheme.textSecondary)
                    .arabicSafeText()
            }

            Button {
                if vm.isProximityRunning {
                    vm.stopProximity()
                } else {
                    vm.startProximityTest(store: store, soundHaptics: soundHaptics)
                }
            } label: {
                Text(vm.isProximityRunning ? l10n.t("إيقاف", "Stop") : l10n.t("بدء اختبار حساس المكالمات", "Start Proximity Test"))
            }
            .buttonStyle(ProPrimaryButtonStyle(color: vm.isProximityRunning ? ProTheme.danger : ProTheme.accent))
        }
        .proCard()
    }
}
