import SwiftUI
import UniformTypeIdentifiers

struct BatteryBoardTabView: View {
    @EnvironmentObject var store: InspectionStore
    @EnvironmentObject var l10n: LocalizationManager
    @EnvironmentObject var soundHaptics: SoundHapticsManager

    @StateObject private var vm = BatteryBoardViewModel()
    @State private var showFileImporter = false

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                stressTestCard
                standbyDrainCard
                analyticsAndPanicCard
                nandSpeedCard
                chargingStabilityCard
            }
            .proTabScrollContent()
        }
        .background(ProTheme.backgroundGradient.ignoresSafeArea())
        .onDisappear {
            if !vm.isStressRunning && !vm.isStandbyRunning && !vm.isNandRunning && !vm.isChargingRunning {
                return
            }
            vm.stopAllTimers()
            store.clearActiveTest()
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.item, .data, .plainText, .json],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                vm.parseImportedFile(url: url, store: store, soundHaptics: soundHaptics)
            }
        }
    }

    // MARK: - 1. Battery Stress Card
    private var stressTestCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(l10n.t("إجهاد البطارية والحرارة", "Battery Stress & Thermal"), systemImage: "flame.fill")
                    .font(.headline)
                    .foregroundColor(ProTheme.textPrimary)
                    .arabicSafeText()
                Spacer()
                ProStatusBadge(status: store.record(for: .batteryStress).status, isArabic: l10n.isArabic)
            }

            Picker("", selection: $vm.stressDurationSeconds) {
                Text(l10n.t("60 ثانية", "60 Sec")).tag(60)
                Text(l10n.t("3 دقائق", "3 Min")).tag(180)
            }
            .pickerStyle(.segmented)
            .disabled(vm.isStressRunning)

            if vm.isStressRunning {
                VStack(spacing: 8) {
                    HStack {
                        Text(vm.stressRemainingText)
                            .font(.title3.monospacedDigit().bold())
                            .foregroundColor(ProTheme.warning)
                        Spacer()
                        Text("\(vm.liveFPS) FPS | \(vm.liveOpsPerSec) ops/s")
                            .font(.caption.monospacedDigit().bold())
                            .foregroundColor(ProTheme.neonCyan)
                    }

                    // Animated GPU Particle Scene during Stress
                    TimelineView(.animation) { timeline in
                        let t = timeline.date.timeIntervalSinceReferenceDate
                        Canvas { context, size in
                            for i in 0..<18 {
                                let angle = t * 2.4 + Double(i) * 0.35
                                let radius = min(size.width, size.height) * 0.36
                                let x = size.width * 0.5 + cos(angle) * radius * (0.4 + 0.6 * sin(t + Double(i)))
                                let y = size.height * 0.5 + sin(angle * 1.3) * radius * 0.7
                                let rect = CGRect(x: x - 4, y: y - 4, width: 8, height: 8)
                                context.fill(
                                    Path(ellipseIn: rect),
                                    with: .color(i % 2 == 0 ? ProTheme.neonCyan : ProTheme.neonPurple)
                                )
                            }
                        }
                        .frame(height: 54)
                        .background(ProTheme.elevated)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }

                    HStack {
                        Text("\(l10n.t("الحرارة", "Thermal")): \(vm.currentThermalLabel)")
                            .font(.caption)
                            .foregroundColor(ProTheme.textSecondary)
                        Spacer()
                        Text("Throttling: \(vm.thermalThrottlingPercent)%")
                            .font(.caption.monospacedDigit())
                            .foregroundColor(vm.thermalThrottlingPercent >= 20 ? ProTheme.danger : ProTheme.success)
                    }
                    ProgressView(value: vm.stressProgress)
                        .tint(ProTheme.warning)
                }
            } else {
                Text(l10n.isArabic ? store.record(for: .batteryStress).summaryAR : store.record(for: .batteryStress).summaryEN)
                    .font(.caption)
                    .foregroundColor(ProTheme.textSecondary)
                    .arabicSafeText()
            }

            // Optional 1%-accurate manual Status Bar % fields
            HStack(spacing: 8) {
                TextField(l10n.t("بداية % (اختياري)", "Start % (opt)"), text: $vm.manualStartBatteryText)
                    .keyboardType(.numberPad)
                    .font(.caption)
                    .padding(8)
                    .background(ProTheme.elevated)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                TextField(l10n.t("نهاية % (اختياري)", "End % (opt)"), text: $vm.manualEndBatteryText)
                    .keyboardType(.numberPad)
                    .font(.caption)
                    .padding(8)
                    .background(ProTheme.elevated)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .disabled(vm.isStressRunning)

            Button {
                if vm.isStressRunning {
                    vm.stopAllTimers()
                    store.clearActiveTest()
                } else {
                    vm.startStressTest(store: store, soundHaptics: soundHaptics, isArabic: l10n.isArabic)
                }
            } label: {
                Text(vm.isStressRunning ? l10n.t("إيقاف الاختبار", "Stop Stress Test") : l10n.t("بدء اختبار الإجهاد", "Start Stress Test"))
            }
            .buttonStyle(ProPrimaryButtonStyle(color: vm.isStressRunning ? ProTheme.danger : ProTheme.accent))
            .disabled(store.isAnyTestRunning && !vm.isStressRunning)
        }
        .proCard()
    }

    // MARK: - 2. Standby Drain Card
    private var standbyDrainCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(l10n.t("تسريب البوردة في السكون", "Standby Board Drain"), systemImage: "moon.zzz.fill")
                    .font(.headline)
                    .foregroundColor(ProTheme.textPrimary)
                    .arabicSafeText()
                Spacer()
                ProStatusBadge(status: store.record(for: .standbyDrain).status, isArabic: l10n.isArabic)
            }

            Picker("", selection: $vm.standbyDurationSeconds) {
                Text(l10n.t("5 دقائق", "5 Min")).tag(300)
                Text(l10n.t("10 دقائق", "10 Min")).tag(600)
            }
            .pickerStyle(.segmented)
            .disabled(vm.isStandbyRunning)

            if vm.isStandbyRunning {
                HStack {
                    Text(vm.standbyRemainingText)
                        .font(.title3.monospacedDigit().bold())
                        .foregroundColor(ProTheme.accent)
                    Spacer()
                    Text(l10n.t("اقفل الشاشة واترك الجهاز", "Lock screen & leave idle"))
                        .font(.caption)
                        .foregroundColor(ProTheme.textSecondary)
                        .arabicSafeText()
                }
                ProgressView(value: vm.standbyProgress)
                    .tint(ProTheme.accent)
            } else {
                Text(l10n.isArabic ? store.record(for: .standbyDrain).summaryAR : store.record(for: .standbyDrain).summaryEN)
                    .font(.caption)
                    .foregroundColor(ProTheme.textSecondary)
                    .arabicSafeText()
            }

            Button {
                if vm.isStandbyRunning {
                    vm.stopAllTimers()
                    store.clearActiveTest()
                } else {
                    vm.startStandbyTest(store: store, soundHaptics: soundHaptics, isArabic: l10n.isArabic)
                }
            } label: {
                Text(vm.isStandbyRunning ? l10n.t("إيقاف", "Stop") : l10n.t("بدء مؤقت السكون", "Start Standby Timer"))
            }
            .buttonStyle(ProSecondaryButtonStyle(color: vm.isStandbyRunning ? ProTheme.danger : ProTheme.accent))
            .disabled(store.isAnyTestRunning && !vm.isStandbyRunning)
        }
        .proCard()
    }

    // MARK: - 3. Analytics & Panic-Full Reader
    private var analyticsAndPanicCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(l10n.t("تحليلات الآيفون وملفات Panic", "Analytics & Panic-Full Reader"), systemImage: "doc.text.magnifyingglass")
                    .font(.headline)
                    .foregroundColor(ProTheme.textPrimary)
                    .arabicSafeText()
                Spacer()
                ProStatusBadge(status: store.record(for: .analyticsCapacity).status, isArabic: l10n.isArabic)
            }

            Text(
                l10n.t(
                    "استورد ملف Analytics (.ips / .json) لاستخراج CycleCount و NominalChargeCapacity، أو ملف panic-full لكشف أعطال البوردة.",
                    "Import Analytics (.ips / .json) for CycleCount & NominalChargeCapacity, or panic-full logs for hardware fault diagnosis."
                )
            )
            .font(.caption)
            .foregroundColor(ProTheme.textSecondary)
            .arabicSafeText()

            if !vm.analyticsReportAR.isEmpty {
                Text(l10n.isArabic ? vm.analyticsReportAR : vm.analyticsReportEN)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(ProTheme.textPrimary)
                    .arabicSafeText()
            }

            if !vm.panicReportAR.isEmpty {
                Text(l10n.isArabic ? vm.panicReportAR : vm.panicReportEN)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(ProTheme.danger)
                    .arabicSafeText()
            }

            HStack(spacing: 10) {
                Button {
                    soundHaptics.playTap()
                    showFileImporter = true
                } label: {
                    Label(l10n.t("استيراد ملف (.ips / .json)", "Import (.ips / .json)"), systemImage: "folder.badge.plus")
                }
                .buttonStyle(ProPrimaryButtonStyle(color: ProTheme.accent))

                Button {
                    soundHaptics.playSuccess()
                    store.updateResult(
                        .panicLogs,
                        status: .passed,
                        summaryAR: "لا توجد ملفات Panic-Full مسجلة",
                        summaryEN: "No Panic-Full logs reported"
                    )
                } label: {
                    Text(l10n.t("لا يوجد Panic", "No Panic"))
                }
                .buttonStyle(ProSecondaryButtonStyle(color: ProTheme.success))
            }
        }
        .proCard()
    }

    // MARK: - 4. NAND Speed Card
    private var nandSpeedCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(l10n.t("سرعة ذاكرة NAND (150MB)", "NAND Storage Speed (150MB)"), systemImage: "internaldrive.fill")
                    .font(.headline)
                    .foregroundColor(ProTheme.textPrimary)
                    .arabicSafeText()
                Spacer()
                ProStatusBadge(status: store.record(for: .nandSpeed).status, isArabic: l10n.isArabic)
            }

            if vm.isNandRunning {
                HStack {
                    ProgressView().tint(ProTheme.accent)
                    Text(vm.nandStatusText)
                        .font(.caption)
                        .foregroundColor(ProTheme.textSecondary)
                    Spacer()
                    Text(vm.nandRemainingText)
                        .font(.caption.monospacedDigit())
                        .foregroundColor(ProTheme.accent)
                }
            } else {
                Text(l10n.isArabic ? store.record(for: .nandSpeed).summaryAR : store.record(for: .nandSpeed).summaryEN)
                    .font(.caption)
                    .foregroundColor(ProTheme.textSecondary)
                    .arabicSafeText()
            }

            Button {
                vm.startNandSpeedTest(store: store, soundHaptics: soundHaptics, isArabic: l10n.isArabic)
            } label: {
                Text(l10n.t("قياس سرعة القراءة والكتابة", "Run 150MB NAND Benchmark"))
            }
            .buttonStyle(ProPrimaryButtonStyle(color: ProTheme.accent))
            .disabled(store.isAnyTestRunning)
        }
        .proCard()
    }

    // MARK: - 5. Charging Stability Card
    private var chargingStabilityCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(l10n.t("استقرار سوكيت الشحن (30ث)", "Charging Socket Stability (30s)"), systemImage: "bolt.fill")
                    .font(.headline)
                    .foregroundColor(ProTheme.textPrimary)
                    .arabicSafeText()
                Spacer()
                ProStatusBadge(status: store.record(for: .chargingStability).status, isArabic: l10n.isArabic)
            }

            if vm.isChargingRunning {
                HStack {
                    Text(vm.chargingRemainingText)
                        .font(.title3.monospacedDigit().bold())
                        .foregroundColor(ProTheme.success)
                    Spacer()
                    Text("\(l10n.t("انقطاعات", "Drops")): \(vm.chargingDisconnectCount)")
                        .font(.caption)
                        .foregroundColor(ProTheme.textSecondary)
                }
                ProgressView(value: vm.chargingProgress)
                    .tint(ProTheme.success)
            } else {
                Text(l10n.isArabic ? store.record(for: .chargingStability).summaryAR : store.record(for: .chargingStability).summaryEN)
                    .font(.caption)
                    .foregroundColor(ProTheme.textSecondary)
                    .arabicSafeText()
            }

            Button {
                if vm.isChargingRunning {
                    vm.stopAllTimers()
                    store.clearActiveTest()
                } else {
                    vm.startChargingTest(store: store, soundHaptics: soundHaptics, isArabic: l10n.isArabic)
                }
            } label: {
                Text(vm.isChargingRunning ? l10n.t("إيقاف", "Stop") : l10n.t("بدء اختبار الشحن (30 ثانية)", "Start 30s Charging Test"))
            }
            .buttonStyle(ProSecondaryButtonStyle(color: vm.isChargingRunning ? ProTheme.danger : ProTheme.success))
            .disabled(store.isAnyTestRunning && !vm.isChargingRunning)
        }
        .proCard()
    }
}
