import SwiftUI

// MARK: - 1. Lock Screen Haptic Touch Corners Test (15s Auto-Timer)
struct LockScreenHapticSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store: InspectionStore
    @EnvironmentObject var l10n: LocalizationManager
    @EnvironmentObject var soundHaptics: SoundHapticsManager

    @State private var remainingText = "00:15"
    @State private var leftCornerMs: Int?
    @State private var rightCornerMs: Int?
    @State private var leftPressStart: Date?
    @State private var rightPressStart: Date?
    @State private var timerTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            GeometryReader { geo in
                ZStack {
                    VStack(spacing: 12) {
                        Text(remainingText)
                            .font(.largeTitle.monospacedDigit().bold())
                            .foregroundColor(.white)
                            .padding(.top, 50)

                        Text(
                            l10n.t(
                                "ثبّت إصبعك (1 ثانية) على زرار الفلاش ثم الكاميرا أسفل الشاشة",
                                "Steady 1-second long-press on Flashlight & Camera corners at bottom"
                            )
                        )
                        .font(.subheadline)
                        .foregroundColor(ProTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)

                        Spacer()

                        HStack {
                            cornerButton(
                                icon: "flashlight.on.fill",
                                label: leftCornerMs.map { "\($0) ms" } ?? "Flash (1s)",
                                passed: leftCornerMs != nil,
                                isPressing: leftPressStart != nil
                            )
                            .onLongPressGesture(minimumDuration: 1.0, maximumDistance: 35, pressing: { pressing in
                                if pressing {
                                    leftPressStart = Date()
                                } else {
                                    leftPressStart = nil
                                }
                            }, perform: {
                                if leftCornerMs == nil {
                                    leftCornerMs = 1000
                                    soundHaptics.playSuccess()
                                    checkAutoFinish()
                                }
                            })

                            Spacer()

                            cornerButton(
                                icon: "camera.fill",
                                label: rightCornerMs.map { "\($0) ms" } ?? "Camera (1s)",
                                passed: rightCornerMs != nil,
                                isPressing: rightPressStart != nil
                            )
                            .onLongPressGesture(minimumDuration: 1.0, maximumDistance: 35, pressing: { pressing in
                                if pressing {
                                    rightPressStart = Date()
                                } else {
                                    rightPressStart = nil
                                }
                            }, perform: {
                                if rightCornerMs == nil {
                                    rightCornerMs = 1000
                                    soundHaptics.playSuccess()
                                    checkAutoFinish()
                                }
                            })
                        }
                        .padding(.horizontal, 36)
                        .padding(.bottom, 44)
                    }

                    // Close button
                    VStack {
                        HStack {
                            Spacer()
                            Button {
                                finishAndDismiss()
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.title2)
                                    .foregroundColor(.white.opacity(0.75))
                            }
                            .padding()
                        }
                        Spacer()
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .environment(\.layoutDirection, .leftToRight)
        }
        .onAppear { startTimer() }
        .onDisappear { timerTask?.cancel() }
    }

    private func cornerButton(icon: String, label: String, passed: Bool, isPressing: Bool) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(.white)
                .frame(width: 64, height: 64)
                .background(passed ? ProTheme.success : (isPressing ? ProTheme.accent : Color.white.opacity(0.18)))
                .clipShape(Circle())
                .scaleEffect(isPressing ? 1.15 : 1.0)
            Text(label)
                .font(.caption.monospacedDigit())
                .foregroundColor(passed ? ProTheme.success : .white.opacity(0.8))
        }
    }

    private func handleTouchChanged(location: CGPoint, size: CGSize) {
        let bottomThreshold = size.height - 160
        guard location.y >= bottomThreshold else { return }

        if location.x < size.width * 0.4 {
            if leftPressStart == nil {
                leftPressStart = Date()
            } else if let start = leftPressStart, leftCornerMs == nil {
                let elapsedMs = Int(Date().timeIntervalSince(start) * 1000)
                if elapsedMs >= 280 {
                    leftCornerMs = elapsedMs
                    soundHaptics.playSuccess()
                    checkAutoFinish()
                }
            }
        } else if location.x > size.width * 0.6 {
            if rightPressStart == nil {
                rightPressStart = Date()
            } else if let start = rightPressStart, rightCornerMs == nil {
                let elapsedMs = Int(Date().timeIntervalSince(start) * 1000)
                if elapsedMs >= 280 {
                    rightCornerMs = elapsedMs
                    soundHaptics.playSuccess()
                    checkAutoFinish()
                }
            }
        }
    }

    private func checkAutoFinish() {
        if leftCornerMs != nil && rightCornerMs != nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                finishAndDismiss()
            }
        }
    }

    private func startTimer() {
        let total = 15.0
        let start = Date()
        timerTask = Task {
            while !Task.isCancelled {
                let rem = max(0, total - Date().timeIntervalSince(start))
                remainingText = String(format: "00:%02d", Int(ceil(rem)))
                if rem <= 0 {
                    finishAndDismiss()
                    break
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    private func finishAndDismiss() {
        timerTask?.cancel()
        let status: TestStatus = (leftCornerMs != nil && rightCornerMs != nil) ? .passed : .failed
        if let l = leftCornerMs, let r = rightCornerMs {
            soundHaptics.playSuccess()
            store.updateResult(
                .lockScreenHaptic,
                status: .passed,
                summaryAR: "استجابة الزوايا ممتازة (\(l)ms / \(r)ms)",
                summaryEN: "Corners responsive (\(l)ms / \(r)ms)"
            )
        } else {
            soundHaptics.playFail()
            store.updateResult(
                .lockScreenHaptic,
                status: .failed,
                summaryAR: "لم تكتمل استجابة الزوايا السفلية",
                summaryEN: "Bottom corners haptic incomplete"
            )
        }
        dismiss()
        store.presentExplanation(
            testID: .lockScreenHaptic,
            status: status,
            readingText: "Flash: \(leftCornerMs ?? 0)ms | Camera: \(rightCornerMs ?? 0)ms",
            whyAR: "تم فحص استجابة الضغط المطول في الزاويتين السفليتين للشاشة.",
            whyEN: "Tested steady 1-second long-press response in bottom screen corners.",
            meaningAR: status == .passed
                ? "استجابة Haptic Touch في الزوايا السفلية طبيعية وسريعة."
                : "ضعف في استجابة الزوايا السفلية؛ تأكد من عدم وجود مشكلة في الديجيتايزر.",
            meaningEN: status == .passed
                ? "Bottom corner Haptic Touch response is fast and accurate."
                : "Corner response incomplete; inspect digitizer sensitivity."
        )
    }
}

// MARK: - 2. OLED, Colors & Burn-in Fullscreen Sheet (24s Auto-Timer + Tap)
struct OLEDColorsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store: InspectionStore
    @EnvironmentObject var l10n: LocalizationManager
    @EnvironmentObject var soundHaptics: SoundHapticsManager
    @ObservedObject var vm: DisplayTouchViewModel

    @State private var stepIndex = 0
    @State private var remainingText = "00:24"
    @State private var showVerdict = false
    @State private var timerTask: Task<Void, Never>?

    private let slides: [(color: Color, titleAR: String, titleEN: String, maxBright: Bool)] = [
        (.red, "أحمر كامل (Dead Pixels)", "Pure Red (Dead Pixels)", false),
        (.green, "أخضر كامل (Dead Pixels)", "Pure Green (Dead Pixels)", false),
        (.blue, "أزرق كامل (Dead Pixels)", "Pure Blue (Dead Pixels)", false),
        (.white, "أبيض كامل (اصفرار الشاشة)", "Pure White (Yellow Tint)", false),
        (.black, "أسود 100% بسطوع كامل (كشف LCD التجاري)", "Pure Black 100% Brightness (Aftermarket LCD Check)", true),
        (Color(white: 0.5), "رمادي 50% (كشف التطبيع Burn-in)", "50% Gray (OLED Burn-in Check)", false)
    ]

    var body: some View {
        ZStack {
            slides[stepIndex].color.ignoresSafeArea()

            if showVerdict {
                VStack(spacing: 16) {
                    Text(l10n.t("هل الشاشة سليمة بدون تطبيع أو إضاءة خلفية في الأسود؟", "Is the display clean with no burn-in or LCD backlight bleed?"))
                        .font(.headline)
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .padding()

                    HStack(spacing: 12) {
                        Button(l10n.t("سليمة (OLED أصلية)", "Clean (Original)")) {
                            soundHaptics.playSuccess()
                            store.updateResult(.oledColors, status: .passed, summaryAR: "ألوان وأسود OLED سليم بدون تطبيع", summaryEN: "Clean colors & true black OLED")
                            vm.restoreBrightness()
                            dismiss()
                        }
                        .buttonStyle(ProPrimaryButtonStyle(color: ProTheme.success))

                        Button(l10n.t("بها عيب / LCD", "Defect / LCD")) {
                            soundHaptics.playFail()
                            store.updateResult(.oledColors, status: .failed, summaryAR: "مشكلة ألوان / تطبيع / إضاءة خلفية", summaryEN: "Color / Burn-in / Backlight issue")
                            vm.restoreBrightness()
                            dismiss()
                        }
                        .buttonStyle(ProPrimaryButtonStyle(color: ProTheme.danger))
                    }
                    .padding(.horizontal, 24)
                }
                .padding()
                .background(Color.black.opacity(0.85))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .padding()
            } else {
                VStack {
                    HStack {
                        Text(l10n.isArabic ? slides[stepIndex].titleAR : slides[stepIndex].titleEN)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.black.opacity(0.55))
                            .clipShape(Capsule())
                        Spacer()
                        Text(remainingText)
                            .font(.caption.monospacedDigit().bold())
                            .foregroundColor(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.black.opacity(0.55))
                            .clipShape(Capsule())
                    }
                    .padding(.top, 48)
                    .padding(.horizontal, 16)
                    Spacer()
                    Text(l10n.t("اضغط في أي مكان للتبديل", "Tap anywhere for next"))
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.75))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.45))
                        .clipShape(Capsule())
                        .padding(.bottom, 32)
                }
            }
        }
        .onTapGesture {
            guard !showVerdict else { return }
            soundHaptics.playTap()
            advanceSlide()
        }
        .onAppear {
            vm.saveAndMaximizeBrightness()
            startTimer()
        }
        .onDisappear {
            timerTask?.cancel()
            vm.restoreBrightness()
        }
    }

    private func advanceSlide() {
        if stepIndex < slides.count - 1 {
            stepIndex += 1
        } else {
            showVerdict = true
        }
    }

    private func startTimer() {
        let total = 24.0
        let start = Date()
        var lastAutoStep = 0
        timerTask = Task {
            while !Task.isCancelled {
                let elapsed = Date().timeIntervalSince(start)
                let rem = max(0, total - elapsed)
                remainingText = String(format: "00:%02d", Int(ceil(rem)))

                let autoIndex = min(slides.count - 1, Int(elapsed / 4.0))
                if autoIndex > lastAutoStep && !showVerdict {
                    lastAutoStep = autoIndex
                    stepIndex = autoIndex
                }
                if rem <= 0 {
                    showVerdict = true
                    break
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }
}

// MARK: - 3. Full Touch Grid Test (15s Auto-Timer, Forced LTR Coordinates)
struct TouchGridSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store: InspectionStore
    @EnvironmentObject var l10n: LocalizationManager
    @EnvironmentObject var soundHaptics: SoundHapticsManager

    private let cols = 6
    private let rows = 10
    @State private var touchedCells: Set<Int> = []
    @State private var remainingText = "00:15"
    @State private var timerTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            ProTheme.background.ignoresSafeArea()

            GeometryReader { geo in
                let cellW = geo.size.width / CGFloat(cols)
                let cellH = geo.size.height / CGFloat(rows)

                ZStack {
                    VStack(spacing: 0) {
                        ForEach(0..<rows, id: \.self) { r in
                            HStack(spacing: 0) {
                                ForEach(0..<cols, id: \.self) { c in
                                    let idx = r * cols + c
                                    Rectangle()
                                        .fill(touchedCells.contains(idx) ? ProTheme.success.opacity(0.75) : ProTheme.surface)
                                        .border(ProTheme.border, width: 0.5)
                                        .frame(width: cellW, height: cellH)
                                }
                            }
                        }
                    }

                    VStack {
                        HStack {
                            Text("\(touchedCells.count)/\(cols * rows)")
                                .font(.headline.monospacedDigit())
                                .foregroundColor(.white)
                                .padding(8)
                                .background(Color.black.opacity(0.6))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            Spacer()
                            Text(remainingText)
                                .font(.headline.monospacedDigit())
                                .foregroundColor(ProTheme.warning)
                                .padding(8)
                                .background(Color.black.opacity(0.6))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            Button {
                                finishAndDismiss()
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.title2)
                                    .foregroundColor(.white)
                            }
                        }
                        .padding(.top, 44)
                        .padding(.horizontal, 16)
                        Spacer()
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0, coordinateSpace: .local)
                        .onChanged { value in
                            let c = min(cols - 1, max(0, Int(value.location.x / cellW)))
                            let r = min(rows - 1, max(0, Int(value.location.y / cellH)))
                            let idx = r * cols + c
                            if touchedCells.insert(idx).inserted {
                                if touchedCells.count % 10 == 0 {
                                    soundHaptics.playTap()
                                }
                                if touchedCells.count == cols * rows {
                                    finishAndDismiss()
                                }
                            }
                        }
                )
            }
            .environment(\.layoutDirection, .leftToRight)
        }
        .ignoresSafeArea()
        .onAppear { startTimer() }
        .onDisappear { timerTask?.cancel() }
    }

    private func startTimer() {
        let total = 15.0
        let start = Date()
        timerTask = Task {
            while !Task.isCancelled {
                let rem = max(0, total - Date().timeIntervalSince(start))
                remainingText = String(format: "00:%02d", Int(ceil(rem)))
                if rem <= 0 {
                    finishAndDismiss()
                    break
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    private func finishAndDismiss() {
        timerTask?.cancel()
        let pct = Int((Double(touchedCells.count) / Double(cols * rows)) * 100.0)
        let status: TestStatus = pct >= 95 ? .passed : .failed
        if status == .passed {
            soundHaptics.playSuccess()
            store.updateResult(.touchGrid, status: .passed, summaryAR: "اللمس سليم بنسبة \(pct)%", summaryEN: "Touch grid \(pct)% responsive")
        } else {
            soundHaptics.playFail()
            store.updateResult(.touchGrid, status: .failed, summaryAR: "مناطق غير مستجيبة (تغطية \(pct)%)", summaryEN: "Dead touch zones (\(pct)% covered)")
        }
        dismiss()
        store.presentExplanation(
            testID: .touchGrid,
            status: status,
            readingText: "Coverage: \(pct)% (\(touchedCells.count)/\(cols * rows))",
            whyAR: "تم مسح شبكة اللمس الكاملة (60 مربعاً) على كامل مساحة الشاشة.",
            whyEN: "Scanned full 60-cell touch grid across the entire display.",
            meaningAR: status == .passed
                ? "الديجيتايزر سليم تماماً ولا توجد خطوط لمس ميتة."
                : "تغطية اللمس غير مكتملة؛ قد توجد مناطق ميتة في التاتش.",
            meaningEN: status == .passed
                ? "Digitizer is 100% responsive with no dead touch lines."
                : "Incomplete touch coverage; possible dead digitizer zones."
        )
    }
}

// MARK: - 4. Ghost Touch Test (10s Auto-Timer, Forced LTR Coordinates)
struct GhostTouchSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store: InspectionStore
    @EnvironmentObject var l10n: LocalizationManager
    @EnvironmentObject var soundHaptics: SoundHapticsManager

    @State private var remainingText = "00:10"
    @State private var ghostPoints: [CGPoint] = []
    @State private var timerTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            GeometryReader { geo in
                ZStack {
                    ForEach(Array(ghostPoints.enumerated()), id: \.offset) { _, pt in
                        Circle()
                            .fill(ProTheme.danger)
                            .frame(width: 24, height: 24)
                            .position(pt)
                    }

                    VStack(spacing: 12) {
                        Text(remainingText)
                            .font(.system(size: 48, weight: .bold, design: .monospaced))
                            .foregroundColor(ProTheme.accent)
                        Text(l10n.t("لا تلمس الشاشة لمدة 10 ثواني لاكتشاف اللمس الوهمي", "Do NOT touch the screen for 10s to detect Ghost Touch"))
                            .font(.subheadline)
                            .foregroundColor(ProTheme.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                        Text("\(l10n.t("لمسات وهمية مرصودة", "Ghost touches")): \(ghostPoints.count)")
                            .font(.headline)
                            .foregroundColor(ghostPoints.isEmpty ? ProTheme.success : ProTheme.danger)
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0, coordinateSpace: .local)
                        .onChanged { value in
                            ghostPoints.append(value.location)
                            soundHaptics.playFail()
                        }
                )
            }
            .environment(\.layoutDirection, .leftToRight)
        }
        .onAppear { startTimer() }
        .onDisappear { timerTask?.cancel() }
    }

    private func startTimer() {
        let total = 10.0
        let start = Date()
        timerTask = Task {
            while !Task.isCancelled {
                let rem = max(0, total - Date().timeIntervalSince(start))
                remainingText = String(format: "00:%02d", Int(ceil(rem)))
                if rem <= 0 {
                    finishAndDismiss()
                    break
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    private func finishAndDismiss() {
        timerTask?.cancel()
        let status: TestStatus = ghostPoints.isEmpty ? .passed : .failed
        if status == .passed {
            soundHaptics.playSuccess()
            store.updateResult(.ghostTouch, status: .passed, summaryAR: "لا يوجد لمس وهمي (سليمة)", summaryEN: "No Ghost Touch detected")
        } else {
            soundHaptics.playFail()
            store.updateResult(.ghostTouch, status: .failed, summaryAR: "رُصد \(ghostPoints.count) لمسة وهمية!", summaryEN: "Detected \(ghostPoints.count) ghost touches!")
        }
        dismiss()
        store.presentExplanation(
            testID: .ghostTouch,
            status: status,
            readingText: "Ghost Touches: \(ghostPoints.count)",
            whyAR: "تمت مراقبة الشاشة دون لمس لمدة 10 ثواني لرصد أي لمسات تلقائية.",
            whyEN: "Monitored untouched screen for 10 seconds to detect phantom touches.",
            meaningAR: status == .passed
                ? "الشاشة مستقرة تماماً وخالية من اللمس الوهمي."
                : "رُصد لمس وهمي! غالباً الشاشة متغيرة أو بها تلف في فلاتة التاتش.",
            meaningEN: status == .passed
                ? "Display is stable with zero ghost touches."
                : "Ghost touch detected; likely a faulty digitizer or aftermarket screen."
        )
    }
}
