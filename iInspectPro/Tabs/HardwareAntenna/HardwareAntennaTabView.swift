import SwiftUI

struct HardwareAntennaTabView: View {
    @EnvironmentObject var store: InspectionStore
    @EnvironmentObject var l10n: LocalizationManager
    @EnvironmentObject var soundHaptics: SoundHapticsManager

    @StateObject private var audioVM = AudioProViewModel()
    @StateObject private var cameraVM = CameraProViewModel()
    @StateObject private var antennaVM = AntennaSensorsViewModel()

    @State private var selectedSection = 0

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                Picker("", selection: $selectedSection) {
                    Text(l10n.t("الصوت", "Audio")).tag(0)
                    Text(l10n.t("الكاميرا", "Camera")).tag(1)
                    Text(l10n.t("الأنتنة", "Antenna")).tag(2)
                    Text(l10n.t("الأمان", "Security")).tag(3)
                }
                .pickerStyle(.segmented)

                switch selectedSection {
                case 0: audioSection
                case 1: cameraSection
                case 2: antennaSection
                default: securityAndButtonsSection
                }
            }
            .proTabScrollContent()
        }
        .background(ProTheme.backgroundGradient.ignoresSafeArea())
        .onDisappear {
            audioVM.cleanupAll()
            cameraVM.cleanupAll()
            antennaVM.cleanupAll()
            store.clearActiveTest()
        }
    }

    // MARK: - Section 0: Audio Pro
    private var audioSection: some View {
        VStack(spacing: 14) {
            // Fake Call
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(l10n.t("المكالمة الوهمية (10ث)", "Fake Call Test (10s)"), systemImage: "phone.fill")
                        .font(.headline).foregroundColor(ProTheme.textPrimary).arabicSafeText()
                    Spacer()
                    ProStatusBadge(status: store.record(for: .fakeCall).status, isArabic: l10n.isArabic)
                }
                if audioVM.isFakeCallRunning {
                    HStack {
                        Text(audioVM.fakeCallStage).font(.caption).foregroundColor(ProTheme.neonCyan).arabicSafeText()
                        Spacer()
                        Text(audioVM.fakeCallRemaining).font(.headline.monospacedDigit()).foregroundColor(ProTheme.warning)
                    }
                } else {
                    Text(l10n.isArabic ? store.record(for: .fakeCall).summaryAR : store.record(for: .fakeCall).summaryEN)
                        .font(.caption).foregroundColor(ProTheme.textSecondary).arabicSafeText()
                }
                Button {
                    audioVM.startFakeCallTest(store: store, soundHaptics: soundHaptics, isArabic: l10n.isArabic)
                } label: {
                    Text(l10n.t("بدء المكالمة الوهمية", "Start Fake Call"))
                }
                .buttonStyle(ProPrimaryButtonStyle(color: ProTheme.accent))
                .disabled(store.isAnyTestRunning)
            }.proCard()

            // Earpiece Endurance
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(l10n.t("تحمّل السماعة العلوية (15ث)", "Earpiece Endurance (15s)"), systemImage: "ear.and.waveform")
                        .font(.headline).foregroundColor(ProTheme.textPrimary).arabicSafeText()
                    Spacer()
                    ProStatusBadge(status: store.record(for: .earpieceEndurance).status, isArabic: l10n.isArabic)
                }
                Text(l10n.t("هز الجهاز بلطف أثناء النغمة لكشف التقطيع الداخلي.", "Gently shake device during tone to detect loose flex."))
                    .font(.caption).foregroundColor(ProTheme.textSecondary).arabicSafeText()
                if audioVM.isEarpieceRunning {
                    Text(audioVM.earpieceRemaining).font(.title3.monospacedDigit().bold()).foregroundColor(ProTheme.warning)
                }
                Button {
                    audioVM.startEarpieceEnduranceTest(store: store, soundHaptics: soundHaptics, isArabic: l10n.isArabic)
                } label: {
                    Text(l10n.t("بدء اختبار التحمّل", "Start 15s Endurance"))
                }
                .buttonStyle(ProSecondaryButtonStyle(color: ProTheme.neonPurple))
                .disabled(store.isAnyTestRunning)
            }.proCard()

            // Stereo & Frequency Sweep
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(l10n.t("الستيريو و Sweep (200-6000Hz)", "Stereo & Freq Sweep"), systemImage: "hifispeaker.2.fill")
                        .font(.headline).foregroundColor(ProTheme.textPrimary).arabicSafeText()
                    Spacer()
                    ProStatusBadge(status: store.record(for: .speakerStereoSweep).status, isArabic: l10n.isArabic)
                }
                if audioVM.isStereoSweepRunning {
                    HStack {
                        Text("\(audioVM.stereoChannelLabel) | \(String(format: "%.0f", audioVM.liveDB)) dB")
                            .font(.caption.monospacedDigit()).foregroundColor(ProTheme.neonCyan)
                        Spacer()
                        Text(audioVM.stereoRemaining).font(.headline.monospacedDigit()).foregroundColor(ProTheme.warning)
                    }
                } else {
                    Text(l10n.isArabic ? store.record(for: .speakerStereoSweep).summaryAR : store.record(for: .speakerStereoSweep).summaryEN)
                        .font(.caption).foregroundColor(ProTheme.textSecondary).arabicSafeText()
                }
                Button {
                    audioVM.startStereoSweepTest(store: store, soundHaptics: soundHaptics, isArabic: l10n.isArabic)
                } label: {
                    Text(l10n.t("تشغيل الستيريو والـ Sweep", "Run Stereo & Sweep"))
                }
                .buttonStyle(ProPrimaryButtonStyle(color: ProTheme.success))
                .disabled(store.isAnyTestRunning)
            }.proCard()

            // Individual Microphones
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(l10n.t("المايكروفونات منفردة", "Microphones Array"), systemImage: "mic.fill")
                        .font(.headline).foregroundColor(ProTheme.textPrimary).arabicSafeText()
                    Spacer()
                    ProStatusBadge(status: store.record(for: .microphones).status, isArabic: l10n.isArabic)
                }
                Picker("", selection: $audioVM.selectedMicIndex) {
                    Text(l10n.t("السفلي", "Bottom")).tag(0)
                    Text(l10n.t("الأمامي", "Front")).tag(1)
                    Text(l10n.t("الخلفي", "Rear")).tag(2)
                }.pickerStyle(.segmented)

                if audioVM.isMicTestRunning {
                    HStack {
                        Text("Live: \(String(format: "%.0f", audioVM.liveDB)) dB").font(.subheadline.monospacedDigit()).foregroundColor(ProTheme.neonCyan)
                        Spacer()
                        Text(audioVM.micRemaining).font(.headline.monospacedDigit()).foregroundColor(ProTheme.warning)
                    }
                }
                Button {
                    audioVM.startMicTest(store: store, soundHaptics: soundHaptics, isArabic: l10n.isArabic)
                } label: {
                    Text(l10n.t("اختبار المايك المحدد (5ث)", "Test Selected Mic (5s)"))
                }
                .buttonStyle(ProSecondaryButtonStyle(color: ProTheme.neonCyan))
                .disabled(store.isAnyTestRunning)
            }.proCard()
        }
    }

    // MARK: - Section 1: Camera Pro
    private var cameraSection: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(l10n.t("فحص العدسات والغبار و OIS", "Camera Lenses, Dust & OIS"), systemImage: "camera.aperture")
                        .font(.headline).foregroundColor(ProTheme.textPrimary).arabicSafeText()
                    Spacer()
                    ProStatusBadge(status: store.record(for: .cameraLenses).status, isArabic: l10n.isArabic)
                }

                if cameraVM.isSessionActive {
                    CameraPreviewRepresentable(session: cameraVM.session)
                        .frame(height: 220)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .saturation(cameraVM.highContrastDustMode ? 0.0 : 1.0)
                        .contrast(cameraVM.highContrastDustMode ? 2.2 : 1.0)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(cameraVM.availableLenses) { lens in
                            Button(lens.rawValue) {
                                soundHaptics.playTap()
                                cameraVM.startCamera(lens: lens)
                            }
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .background(cameraVM.activeLens == lens && cameraVM.isSessionActive ? ProTheme.accent : ProTheme.elevated)
                            .foregroundColor(.white)
                            .clipShape(Capsule())
                        }
                    }
                }

                Toggle(l10n.t("وضع التباين العالي (لكشف الغبار)", "High-Contrast Dust Mode"), isOn: $cameraVM.highContrastDustMode)
                    .font(.caption).foregroundColor(ProTheme.textSecondary)

                HStack(spacing: 10) {
                    Button(l10n.t("عدسات سليمة", "Lenses OK")) {
                        soundHaptics.playSuccess()
                        cameraVM.stopCamera()
                        store.updateResult(.cameraLenses, status: .passed, summaryAR: "كل العدسات صافية بدون غبار أو رعشة OIS", summaryEN: "All lenses clean, no OIS jitter")
                    }.buttonStyle(ProPrimaryButtonStyle(color: ProTheme.success))

                    Button(l10n.t("غبار / عيب OIS", "Dust / OIS Issue")) {
                        soundHaptics.playFail()
                        cameraVM.stopCamera()
                        store.updateResult(.cameraLenses, status: .failed, summaryAR: "رُصد غبار أو عطل OIS في العدسة", summaryEN: "Dust or OIS issue detected")
                    }.buttonStyle(ProSecondaryButtonStyle(color: ProTheme.danger))
                }
            }.proCard()

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(l10n.t("الفلاش التدريجي و LiDAR", "Flash Ramp & LiDAR"), systemImage: "flashlight.on.fill")
                        .font(.headline).foregroundColor(ProTheme.textPrimary).arabicSafeText()
                    Spacer()
                    ProStatusBadge(status: store.record(for: .flashAndLidar).status, isArabic: l10n.isArabic)
                }
                Text("LiDAR: \(cameraVM.lidarSupported ? l10n.t("مدعوم", "Supported") : l10n.t("غير مدعوم", "Not Available"))")
                    .font(.caption).foregroundColor(ProTheme.neonCyan)
                if cameraVM.isTorchRunning {
                    Text("\(cameraVM.torchLevelText) — \(cameraVM.torchRemaining)")
                        .font(.headline.monospacedDigit()).foregroundColor(ProTheme.warning)
                }
                Button {
                    cameraVM.startTorchTest(store: store, soundHaptics: soundHaptics, isArabic: l10n.isArabic)
                } label: {
                    Text(l10n.t("اختبار الفلاش (25→50→100%) خلال 5ث", "Test Flash (25→50→100%) 5s"))
                }
                .buttonStyle(ProPrimaryButtonStyle(color: ProTheme.warning))
                .disabled(store.isAnyTestRunning)
            }.proCard()
        }
    }

    // MARK: - Section 2: Antenna, NFC & Seal
    private var antennaSection: some View {
        VStack(spacing: 14) {
            // Wi-Fi Near vs Far
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(l10n.t("أنتنة الوايفاي (قريب vs بعيد)", "Wi-Fi Antenna (Near vs Far)"), systemImage: "wifi")
                        .font(.headline).foregroundColor(ProTheme.textPrimary).arabicSafeText()
                    Spacer()
                    ProStatusBadge(status: store.record(for: .wifiAntenna).status, isArabic: l10n.isArabic)
                }
                Text(
                    antennaVM.wifiNearSummary.isEmpty
                        ? l10n.t("الخطوة 1 من 2: قف على بُعد 1 متر من الراوتر واضغط المرحلة 1.", "Step 1 of 2: Stand 1m from router and tap Stage 1.")
                        : l10n.t("الخطوة 2 من 2: ابتعد 5-7 أمتار عن الراوتر واضغط المرحلة 2.", "Step 2 of 2: Move 5-7m away and tap Stage 2.")
                )
                .font(.caption).foregroundColor(ProTheme.textSecondary).arabicSafeText()

                if !antennaVM.wifiNearSummary.isEmpty {
                    Text("1m: \(antennaVM.wifiNearSummary)").font(.caption.monospacedDigit()).foregroundColor(ProTheme.neonCyan)
                }
                if !antennaVM.wifiFarSummary.isEmpty {
                    Text("5-7m: \(antennaVM.wifiFarSummary)").font(.caption.monospacedDigit()).foregroundColor(ProTheme.neonPurple)
                }
                HStack(spacing: 10) {
                    Button(l10n.t("مرحلة 1: قريب (1م)", "Stage 1: Near (1m)")) {
                        antennaVM.runWifiStage(isNear: true, store: store, soundHaptics: soundHaptics, isArabic: l10n.isArabic)
                    }.buttonStyle(ProPrimaryButtonStyle(color: ProTheme.accent)).disabled(store.isAnyTestRunning)

                    Button(l10n.t("مرحلة 2: بعيد (6م)", "Stage 2: Far (6m)")) {
                        antennaVM.runWifiStage(isNear: false, store: store, soundHaptics: soundHaptics, isArabic: l10n.isArabic)
                    }.buttonStyle(ProSecondaryButtonStyle(color: ProTheme.neonPurple)).disabled(store.isAnyTestRunning)
                }
            }.proCard()

            // Bluetooth & GPS
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(l10n.t("البلوتوث BLE والـ GPS", "Bluetooth BLE & GPS"), systemImage: "antenna.radiowaves.left.and.right")
                        .font(.headline).foregroundColor(ProTheme.textPrimary).arabicSafeText()
                    Spacer()
                    ProStatusBadge(status: store.record(for: .bluetoothRSSI).status, isArabic: l10n.isArabic)
                }
                HStack(spacing: 10) {
                    Button(antennaVM.isBLERunning ? antennaVM.bleRemaining : l10n.t("فحص BLE (10ث)", "Scan BLE (10s)")) {
                        antennaVM.startBLETest(store: store, soundHaptics: soundHaptics, isArabic: l10n.isArabic)
                    }.buttonStyle(ProPrimaryButtonStyle(color: ProTheme.accent)).disabled(store.isAnyTestRunning)

                    Button(antennaVM.isGPSRunning ? antennaVM.gpsRemaining : l10n.t("فحص GPS (10ث)", "Test GPS (10s)")) {
                        antennaVM.startGPSTest(store: store, soundHaptics: soundHaptics, isArabic: l10n.isArabic)
                    }.buttonStyle(ProSecondaryButtonStyle(color: ProTheme.success)).disabled(store.isAnyTestRunning)
                }
            }.proCard()

            // NFC Quick Check Card (Shortcuts-ready, clean shop UX)
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(l10n.t("فحص الـ NFC السريع", "Quick NFC Check"), systemImage: "wave.3.right.circle.fill")
                        .font(.headline).foregroundColor(ProTheme.textPrimary).arabicSafeText()
                    Spacer()
                    ProStatusBadge(status: store.record(for: .wirelessNFC).status, isArabic: l10n.isArabic)
                }
                Text(
                    l10n.t(
                        "افتح تطبيق Shortcuts ← Automation ← NFC وقرب أي كارت مترو/فيزا في ثانيتين، ثم سجّل النتيجة رسمياً في التقرير:",
                        "Open Apple Shortcuts > Automation > NFC and tap any NFC card in 2s, then record the official result:"
                    )
                )
                .font(.caption).foregroundColor(ProTheme.textSecondary).arabicSafeText()

                Button {
                    soundHaptics.playTap()
                    antennaVM.openShortcutsApp()
                } label: {
                    Label(l10n.t("فتح تطبيق Shortcuts", "Open Shortcuts App"), systemImage: "arrow.up.forward.app.fill")
                }
                .buttonStyle(ProSecondaryButtonStyle(color: ProTheme.neonCyan))

                HStack(spacing: 10) {
                    Button(l10n.t("شغال ✅", "Working ✅")) {
                        antennaVM.markNFCResult(passed: true, store: store, soundHaptics: soundHaptics)
                    }.buttonStyle(ProPrimaryButtonStyle(color: ProTheme.success))

                    Button(l10n.t("فاصل ❌", "Failed ❌")) {
                        antennaVM.markNFCResult(passed: false, store: store, soundHaptics: soundHaptics)
                    }.buttonStyle(ProSecondaryButtonStyle(color: ProTheme.danger))
                }
            }.proCard()

            // Barometer Baseline ΔP
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(l10n.t("البارومتر وعزل الضغط (ΔP)", "Barometer Seal (ΔP)"), systemImage: "barometer")
                        .font(.headline).foregroundColor(ProTheme.textPrimary).arabicSafeText()
                    Spacer()
                    ProStatusBadge(status: store.record(for: .barometerSeal).status, isArabic: l10n.isArabic)
                }
                if antennaVM.isBarometerRunning {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("ΔP: \(String(format: "%.2f", antennaVM.pressureDeltaHPa)) hPa")
                                .font(.subheadline.monospacedDigit().bold()).foregroundColor(ProTheme.neonCyan)
                            Spacer()
                            Text(antennaVM.barometerRemaining).font(.headline.monospacedDigit()).foregroundColor(ProTheme.warning)
                        }
                        Text(antennaVM.barometerInstruction)
                            .font(.caption).foregroundColor(ProTheme.textPrimary).arabicSafeText()
                    }
                } else {
                    Text(l10n.t("مؤشر تقريبي لعزل الضغط فقط (≥ 0.8 hPa = سليم، < 0.3 hPa = لا يوجد عزل ملحوظ).", "Approx seal indicator only (≥ 0.8 hPa = OK, < 0.3 hPa = No noticeable seal)."))
                        .font(.caption).foregroundColor(ProTheme.textSecondary).arabicSafeText()
                }

                Button(antennaVM.isBarometerRunning ? antennaVM.barometerRemaining : l10n.t("بدء فحص البارومتر (8ث)", "Start Barometer (8s)")) {
                    antennaVM.startBarometerTest(store: store, soundHaptics: soundHaptics, isArabic: l10n.isArabic)
                }.buttonStyle(ProPrimaryButtonStyle(color: ProTheme.accent)).disabled(store.isAnyTestRunning)
            }.proCard()
        }
    }

    // MARK: - Section 3: Buttons, Biometrics & Bypass/MDM
    private var securityAndButtonsSection: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(l10n.t("أزرار الصوت والدوران والـ Taptic", "Volume, Rotation & Taptic"), systemImage: "iphone.radiowaves.left.and.right")
                        .font(.headline).foregroundColor(ProTheme.textPrimary).arabicSafeText()
                    Spacer()
                    ProStatusBadge(status: store.record(for: .buttonsAndSensors).status, isArabic: l10n.isArabic)
                }
                HStack(spacing: 10) {
                    Button(antennaVM.isButtonsRunning ? antennaVM.buttonsRemaining : l10n.t("اختبار الأزرار والدوران (10ث)", "Buttons & Orient (10s)")) {
                        antennaVM.startButtonsAndOrientationTest(store: store, soundHaptics: soundHaptics, isArabic: l10n.isArabic)
                    }.buttonStyle(ProPrimaryButtonStyle(color: ProTheme.accent)).disabled(store.isAnyTestRunning)

                    Button(l10n.t("نبضة Taptic", "Taptic Pulse")) {
                        soundHaptics.playTick()
                    }.buttonStyle(ProSecondaryButtonStyle(color: ProTheme.neonPurple))
                }
            }.proCard()

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Face ID / Touch ID", systemImage: "faceid")
                        .font(.headline).foregroundColor(ProTheme.textPrimary)
                    Spacer()
                    ProStatusBadge(status: store.record(for: .biometrics).status, isArabic: l10n.isArabic)
                }
                Button(l10n.t("فحص البصمة / Face ID", "Verify Biometrics")) {
                    antennaVM.testBiometrics(store: store, soundHaptics: soundHaptics, isArabic: l10n.isArabic)
                }.buttonStyle(ProPrimaryButtonStyle(color: ProTheme.success))
            }.proCard()

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(l10n.t("كشف iCloud Bypass و MDM", "iCloud Bypass & MDM Checklist"), systemImage: "lock.shield.fill")
                        .font(.headline).foregroundColor(ProTheme.textPrimary).arabicSafeText()
                    Spacer()
                    ProStatusBadge(status: store.record(for: .icloudMDM).status, isArabic: l10n.isArabic)
                }
                Toggle(l10n.t("لا يوجد ملف إدارة MDM في الإعدادات ← عام ← VPN", "No MDM Profile in Settings > General > VPN"), isOn: $antennaVM.mdmCleanConfirmed)
                    .font(.caption).foregroundColor(ProTheme.textSecondary)
                Toggle(l10n.t("الشبكة والـ Apple ID يقبلان تسجيل الدخول/الفورمات", "Cellular & Apple ID clean (Not Bypassed)"), isOn: $antennaVM.icloudCleanConfirmed)
                    .font(.caption).foregroundColor(ProTheme.textSecondary)

                HStack(spacing: 10) {
                    Button(l10n.t("نظيف رسمي", "Clean Official")) {
                        soundHaptics.playSuccess()
                        store.updateResult(.icloudMDM, status: .passed, summaryAR: "جهاز رسمي خالي من MDM و Bypass", summaryEN: "Official clean (No MDM / Bypass)")
                    }.buttonStyle(ProPrimaryButtonStyle(color: ProTheme.success))

                    Button(l10n.t("مقيد MDM / Bypass", "MDM / Bypass")) {
                        soundHaptics.playFail()
                        store.updateResult(.icloudMDM, status: .failed, summaryAR: "تحذير: الجهاز مقيد MDM أو Bypass!", summaryEN: "ALERT: MDM or Bypass detected!")
                    }.buttonStyle(ProSecondaryButtonStyle(color: ProTheme.danger))
                }
            }.proCard()
        }
    }
}
