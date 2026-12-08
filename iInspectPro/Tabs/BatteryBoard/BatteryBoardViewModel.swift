import Foundation
import UIKit
import QuartzCore

@MainActor
final class BatteryBoardViewModel: ObservableObject {
    // Stress Test
    @Published var isStressRunning = false
    @Published var stressDurationSeconds = 60
    @Published var stressRemainingText = "00:00"
    @Published var stressProgress: Double = 0
    @Published var currentThermalLabel = "Nominal"
    @Published var stressStartBattery: Int = 0
    @Published var stressCurrentBattery: Int = 0
    @Published var liveOpsPerSec: Int = 0
    @Published var liveFPS: Int = 0
    @Published var thermalThrottlingPercent: Int = 0
    @Published var manualStartBatteryText: String = ""
    @Published var manualEndBatteryText: String = ""

    private var stressTask: Task<Void, Never>?
    private var stressFlag = false
    private let opsLock = NSLock()
    private var totalOpsCount: Int64 = 0
    private var savedBrightness: CGFloat?
    private var displayLink: CADisplayLink?
    private var frameCount = 0
    private var lastFrameTS: CFTimeInterval = 0

    // Standby Drain Test
    @Published var isStandbyRunning = false
    @Published var standbyDurationSeconds = 300
    @Published var standbyRemainingText = "00:00"
    @Published var standbyProgress: Double = 0
    @Published var standbyStartBattery: Int = 0
    private var standbyTask: Task<Void, Never>?

    // NAND Speed Test
    @Published var isNandRunning = false
    @Published var nandRemainingText = "00:00"
    @Published var nandStatusText = ""
    private var nandTask: Task<Void, Never>?

    // Charging Stability Test
    @Published var isChargingRunning = false
    @Published var chargingRemainingText = "00:00"
    @Published var chargingProgress: Double = 0
    @Published var chargingDisconnectCount = 0
    private var chargingTask: Task<Void, Never>?

    // Analytics & Panic
    @Published var analyticsReportAR = ""
    @Published var analyticsReportEN = ""
    @Published var panicReportAR = ""
    @Published var panicReportEN = ""

    init() {
    }

    func stopAllTimers() {
        stressFlag = false
        stressTask?.cancel()
        stressTask = nil
        isStressRunning = false
        stopStressDisplayLink()
        restoreBrightness()

        standbyTask?.cancel()
        standbyTask = nil
        isStandbyRunning = false

        nandTask?.cancel()
        nandTask = nil
        isNandRunning = false

        chargingTask?.cancel()
        chargingTask = nil
        isChargingRunning = false
    }

    private func restoreBrightness() {
        if let saved = savedBrightness {
            UIScreen.main.brightness = saved
            savedBrightness = nil
        }
    }

    private func stopStressDisplayLink() {
        displayLink?.invalidate()
        displayLink = nil
    }

    // MARK: - 1. Real Multi-Core CPU + GPU Stress Test
    func startStressTest(store: InspectionStore, soundHaptics: SoundHapticsManager, isArabic: Bool) {
        guard !store.isAnyTestRunning else { return }
        stopAllTimers()
        store.startActiveTest(title: InspectionTestID.batteryStress.title(isArabic: isArabic)) { [weak self] in
            self?.stopAllTimers()
        }
        UIDevice.current.isBatteryMonitoringEnabled = true

        if savedBrightness == nil {
            savedBrightness = UIScreen.main.brightness
        }
        UIScreen.main.brightness = 1.0

        let total = Double(stressDurationSeconds)
        let startLevel = currentBatteryPercent()
        stressStartBattery = startLevel
        stressCurrentBattery = startLevel
        isStressRunning = true
        stressFlag = true
        liveOpsPerSec = 0
        thermalThrottlingPercent = 0
        opsLock.lock()
        totalOpsCount = 0
        opsLock.unlock()
        soundHaptics.playTap()

        // Start FPS monitor
        frameCount = 0
        lastFrameTS = 0
        let link = CADisplayLink(target: self, selector: #selector(handleStressFrame(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        displayLink = link

        // Heavy multi-core concurrentPerform without sleep
        let cores = max(2, ProcessInfo.processInfo.activeProcessorCount)
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            DispatchQueue.concurrentPerform(iterations: cores) { idx in
                var x = Double(idx + 1) * 1.123456
                while self?.stressFlag == true {
                    for i in 0..<25_000 {
                        x = sin(x + Double(i)) * cos(x) + sqrt(abs(x) + 1.001)
                    }
                    if x.isNaN || x.isInfinite { x = 1.5 }
                    if let self {
                        self.opsLock.lock()
                        self.totalOpsCount += 1
                        self.opsLock.unlock()
                    }
                }
            }
        }

        let startDate = Date()
        var lastOpsSample: Int64 = 0
        var lastSampleDate = startDate
        var earlyOpsSamples: [Int] = []
        var lateOpsSamples: [Int] = []

        stressTask = Task {
            while !Task.isCancelled {
                let now = Date()
                let elapsed = now.timeIntervalSince(startDate)
                let remaining = max(0, total - elapsed)
                stressProgress = min(1.0, elapsed / total)
                stressRemainingText = formatTime(remaining)
                stressCurrentBattery = currentBatteryPercent()
                currentThermalLabel = thermalStateString(ProcessInfo.processInfo.thermalState, isArabic: isArabic)

                let dt = max(0.1, now.timeIntervalSince(lastSampleDate))
                opsLock.lock()
                let currentOps = totalOpsCount
                opsLock.unlock()
                let deltaOps = currentOps - lastOpsSample
                let opsPerSec = Int(Double(deltaOps) / dt)
                liveOpsPerSec = opsPerSec
                lastOpsSample = currentOps
                lastSampleDate = now

                if elapsed <= 15.0 {
                    if opsPerSec > 0 { earlyOpsSamples.append(opsPerSec) }
                } else if remaining <= 15.0 {
                    if opsPerSec > 0 { lateOpsSamples.append(opsPerSec) }
                }

                if !earlyOpsSamples.isEmpty && !lateOpsSamples.isEmpty {
                    let earlyAvg = Double(earlyOpsSamples.reduce(0, +)) / Double(earlyOpsSamples.count)
                    let lateAvg = Double(lateOpsSamples.reduce(0, +)) / Double(lateOpsSamples.count)
                    if earlyAvg > 0 {
                        let dropPct = max(0, Int(((earlyAvg - lateAvg) / earlyAvg) * 100.0))
                        thermalThrottlingPercent = dropPct
                    }
                }

                if remaining <= 0 {
                    finishStressTest(store: store, soundHaptics: soundHaptics, isArabic: isArabic)
                    break
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    @objc private func handleStressFrame(_ link: CADisplayLink) {
        if lastFrameTS == 0 {
            lastFrameTS = link.timestamp
            return
        }
        frameCount += 1
        let dt = link.timestamp - lastFrameTS
        if dt >= 0.25 {
            liveFPS = Int((Double(frameCount) / dt).rounded())
            frameCount = 0
            lastFrameTS = link.timestamp
        }
    }

    private func finishStressTest(store: InspectionStore, soundHaptics: SoundHapticsManager, isArabic: Bool) {
        stressFlag = false
        stopStressDisplayLink()
        restoreBrightness()
        store.clearActiveTest()
        isStressRunning = false
        stressProgress = 1.0
        stressRemainingText = "00:00"

        let endBattery = currentBatteryPercent()
        stressCurrentBattery = endBattery
        let systemDrop = max(0, stressStartBattery - endBattery)

        // Optional manual 1%-accurate calculation from Status Bar
        let manualDrop: Int? = {
            if let s = Int(manualStartBatteryText.trimmingCharacters(in: .whitespaces)),
               let e = Int(manualEndBatteryText.trimmingCharacters(in: .whitespaces)),
               s >= e, s <= 100, e >= 0 {
                return s - e
            }
            return nil
        }()

        let effectiveDrop = manualDrop ?? systemDrop
        let dropTextAR = manualDrop != nil
            ? "هبوط دقيق \(effectiveDrop)%"
            : (systemDrop == 0 ? "أقل من 5% حسب قراءة النظام" : "هبوط \(systemDrop)%")
        let dropTextEN = manualDrop != nil
            ? "Exact drop \(effectiveDrop)%"
            : (systemDrop == 0 ? "<5% (System 5% step)" : "Drop \(systemDrop)%")

        let thermal = ProcessInfo.processInfo.thermalState
        let throttle = thermalThrottlingPercent
        let isThermalHealthy = (thermal == .nominal || thermal == .fair)

        let finalStatus: TestStatus
        if thermal == .critical || effectiveDrop > 8 || throttle >= 35 {
            finalStatus = .failed
            soundHaptics.playFail()
            store.updateResult(
                .batteryStress,
                status: .failed,
                summaryAR: "\(dropTextAR) | Throttling \(throttle)% | حرارة: \(thermalStateString(thermal, isArabic: true))",
                summaryEN: "\(dropTextEN) | Throttling \(throttle)% | Thermal: \(thermalStateString(thermal, isArabic: false))"
            )
        } else if systemDrop <= 5 && throttle < 25 && isThermalHealthy && (manualDrop == nil || effectiveDrop <= 5) {
            finalStatus = .passed
            soundHaptics.playSuccess()
            store.updateResult(
                .batteryStress,
                status: .passed,
                summaryAR: "ممتاز: \(dropTextAR) | Throttling \(throttle)% | \(liveFPS) FPS",
                summaryEN: "Healthy: \(dropTextEN) | Throttling \(throttle)% | \(liveFPS) FPS"
            )
        } else {
            finalStatus = .warning
            soundHaptics.playWarning()
            store.updateResult(
                .batteryStress,
                status: .warning,
                summaryAR: "\(dropTextAR) | Throttling \(throttle)% | حرارة: \(thermalStateString(thermal, isArabic: true))",
                summaryEN: "\(dropTextEN) | Throttling \(throttle)% | Thermal: \(thermalStateString(thermal, isArabic: false))"
            )
        }

        store.presentExplanation(
            testID: .batteryStress,
            status: finalStatus,
            readingText: "\(isArabic ? dropTextAR : dropTextEN) | Throttling: \(throttle)% | \(liveFPS) FPS",
            whyAR: "تم الضغط على كل أنوية المعالج مع سطوع 100% ومراقبة هبوط الأداء بين بداية الاختبار ونهايته.",
            whyEN: "All CPU cores were stressed at 100% brightness while tracking thermal throttling and frame stability.",
            meaningAR: finalStatus == .passed
                ? "البطارية والمعالج يتحملان الضغط العالي بثبات بدون سخونة مفرطة أو تراجع في الأداء."
                : "يوجد هبوط ملحوظ في البطارية أو اختناق حراري؛ يُنصح بمراجعة صحة البطارية وتعديل السعر عند الحاجة.",
            meaningEN: finalStatus == .passed
                ? "Battery and CPU handle heavy load stably without excessive heat or throttling."
                : "Noticeable battery drain or thermal throttling detected; verify battery health and adjust pricing if needed."
        )
    }

    // MARK: - 2. Standby Drain Test
    func startStandbyTest(store: InspectionStore, soundHaptics: SoundHapticsManager, isArabic: Bool) {
        guard !store.isAnyTestRunning else { return }
        stopAllTimers()
        store.startActiveTest(title: InspectionTestID.standbyDrain.title(isArabic: isArabic)) { [weak self] in
            self?.stopAllTimers()
        }
        UIDevice.current.isBatteryMonitoringEnabled = true
        let total = Double(standbyDurationSeconds)
        standbyStartBattery = currentBatteryPercent()
        isStandbyRunning = true
        soundHaptics.playTap()

        let startDate = Date()
        standbyTask = Task {
            while !Task.isCancelled {
                let elapsed = Date().timeIntervalSince(startDate)
                let remaining = max(0, total - elapsed)
                standbyProgress = min(1.0, elapsed / total)
                standbyRemainingText = formatTime(remaining)

                if remaining <= 0 {
                    finishStandbyTest(store: store, soundHaptics: soundHaptics)
                    break
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    private func finishStandbyTest(store: InspectionStore, soundHaptics: SoundHapticsManager) {
        store.clearActiveTest()
        isStandbyRunning = false
        standbyProgress = 1.0
        standbyRemainingText = "00:00"
        let drop = max(0, standbyStartBattery - currentBatteryPercent())

        let status: TestStatus = drop >= 5 ? .failed : .passed
        if status == .failed {
            soundHaptics.playFail()
            store.updateResult(
                .standbyDrain,
                status: .failed,
                summaryAR: "احتمال تسريب بوردة: هبوط \(drop)% في السكون",
                summaryEN: "Possible Board Drain: \(drop)% drop in standby"
            )
        } else {
            soundHaptics.playSuccess()
            let txtAR = drop == 0 ? "سليم: أقل من 5% حسب قراءة النظام" : "هبوط \(drop)% في السكون"
            let txtEN = drop == 0 ? "Clean: <5% (System 5% step)" : "\(drop)% standby drop"
            store.updateResult(.standbyDrain, status: .passed, summaryAR: txtAR, summaryEN: txtEN)
        }

        store.presentExplanation(
            testID: .standbyDrain,
            status: status,
            readingText: "\(drop)% Standby Drain",
            whyAR: "تمت مقارنة نسبة البطارية قبل قفل الشاشة وبعد انتهاء مدة السكون.",
            whyEN: "Battery percentage was compared before and after the standby period.",
            meaningAR: status == .passed
                ? "لا يوجد سحب تيار غير طبيعي على البوردة أثناء السكون."
                : "هبوط البطارية في السكون يشير لاحتمال تسريب في البوردة (Short/Leakage).",
            meaningEN: status == .passed
                ? "No abnormal standby board current draw detected."
                : "Standby drain suggests possible logic board power leakage."
        )
    }

    // MARK: - 3. NAND Speed Test (150MB Temp Write/Read)
    func startNandSpeedTest(store: InspectionStore, soundHaptics: SoundHapticsManager, isArabic: Bool) {
        guard !store.isAnyTestRunning else { return }
        stopAllTimers()
        store.startActiveTest(title: InspectionTestID.nandSpeed.title(isArabic: isArabic)) { [weak self] in
            self?.stopAllTimers()
        }
        isNandRunning = true
        nandStatusText = isArabic ? "جاري كتابة وقراءة 150MB..." : "Writing & reading 150MB..."
        soundHaptics.playTap()

        let maxSeconds = 20.0
        let startDate = Date()

        nandTask = Task {
            let timerLoop = Task {
                while !Task.isCancelled {
                    let remaining = max(0, maxSeconds - Date().timeIntervalSince(startDate))
                    nandRemainingText = formatTime(remaining)
                    if remaining <= 0 { break }
                    try? await Task.sleep(nanoseconds: 250_000_000)
                }
            }

            let result = await Task.detached(priority: .userInitiated) { () -> (writeMBps: Double, readMBps: Double, ok: Bool) in
                let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("iInspect_nand_test.bin")
                defer { try? FileManager.default.removeItem(at: tempURL) }

                let totalBytes = 150 * 1024 * 1024
                let chunkSize = 5 * 1024 * 1024
                let chunk = Data(repeating: 0xA5, count: chunkSize)

                do {
                    FileManager.default.createFile(atPath: tempURL.path, contents: nil)
                    let writeStart = CFAbsoluteTimeGetCurrent()
                    let handle = try FileHandle(forWritingTo: tempURL)
                    let iterations = totalBytes / chunkSize
                    for _ in 0..<iterations {
                        if Task.isCancelled { break }
                        try handle.write(contentsOf: chunk)
                    }
                    try handle.synchronize()
                    try handle.close()
                    let writeElapsed = max(0.01, CFAbsoluteTimeGetCurrent() - writeStart)
                    let writeSpeed = 150.0 / writeElapsed

                    let readStart = CFAbsoluteTimeGetCurrent()
                    let readHandle = try FileHandle(forReadingFrom: tempURL)
                    while true {
                        if Task.isCancelled { break }
                        let data = try readHandle.read(upToCount: chunkSize)
                        if data == nil || data?.isEmpty == true { break }
                    }
                    try readHandle.close()
                    let readElapsed = max(0.01, CFAbsoluteTimeGetCurrent() - readStart)
                    let readSpeed = 150.0 / readElapsed

                    return (writeSpeed, readSpeed, true)
                } catch {
                    return (0, 0, false)
                }
            }.value

            timerLoop.cancel()
            store.clearActiveTest()
            isNandRunning = false
            nandRemainingText = "00:00"

            if result.ok {
                store.nandWriteMBps = result.writeMBps
                store.nandReadMBps = result.readMBps
                let wStr = String(format: "%.0f", result.writeMBps)
                let rStr = String(format: "%.0f", result.readMBps)
                nandStatusText = "W: \(wStr) MB/s | R: \(rStr) MB/s"

                let status: TestStatus = (result.writeMBps < 200 || result.readMBps < 300) ? .warning : .passed
                if status == .warning {
                    soundHaptics.playWarning()
                    store.updateResult(
                        .nandSpeed,
                        status: .warning,
                        summaryAR: "سرعة متوسطة (كتابة \(wStr) / قراءة \(rStr) MB/s)",
                        summaryEN: "Moderate Speed (W: \(wStr) / R: \(rStr) MB/s)"
                    )
                } else {
                    soundHaptics.playSuccess()
                    store.updateResult(
                        .nandSpeed,
                        status: .passed,
                        summaryAR: "ممتازة (كتابة \(wStr) / قراءة \(rStr) MB/s)",
                        summaryEN: "Fast NVMe (W: \(wStr) / R: \(rStr) MB/s)"
                    )
                }
                store.presentExplanation(
                    testID: .nandSpeed,
                    status: status,
                    readingText: "Write: \(wStr) MB/s | Read: \(rStr) MB/s",
                    whyAR: "تمت كتابة وقراءة 150MB فعلياً على وحدة التخزين ثم مسحها فوراً.",
                    whyEN: "Measured actual 150MB sequential write and read throughput on internal storage.",
                    meaningAR: status == .passed
                        ? "سرعة الذاكرة طبيعية ومطابقة لذاكرة NVMe الأصلية."
                        : "السرعة أقل من المعتاد؛ قد تكون الذاكرة ممتلئة جداً أو تم رفع المساحة تجارياً.",
                    meaningEN: status == .passed
                        ? "Storage speed matches normal Apple NVMe performance."
                        : "Speed is below typical NVMe rates; storage may be nearly full or upgraded."
                )
            } else {
                soundHaptics.playFail()
                nandStatusText = isArabic ? "تعذر إتمام اختبار الذاكرة" : "NAND test failed"
                store.updateResult(
                    .nandSpeed,
                    status: .failed,
                    summaryAR: "فشل اختبار القراءة والكتابة",
                    summaryEN: "Read/Write test failed"
                )
            }
        }
    }

    // MARK: - 4. Charging Stability Test (30s)
    func startChargingTest(store: InspectionStore, soundHaptics: SoundHapticsManager, isArabic: Bool) {
        guard !store.isAnyTestRunning else { return }
        stopAllTimers()
        store.startActiveTest(title: InspectionTestID.chargingStability.title(isArabic: isArabic)) { [weak self] in
            self?.stopAllTimers()
        }
        UIDevice.current.isBatteryMonitoringEnabled = true
        let total = 30.0
        isChargingRunning = true
        chargingDisconnectCount = 0
        soundHaptics.playTap()

        let startDate = Date()
        var lastChargingState = UIDevice.current.batteryState
        var wasEverCharging = (lastChargingState == .charging || lastChargingState == .full)

        chargingTask = Task {
            while !Task.isCancelled {
                let elapsed = Date().timeIntervalSince(startDate)
                let remaining = max(0, total - elapsed)
                chargingProgress = min(1.0, elapsed / total)
                chargingRemainingText = formatTime(remaining)

                let currentState = UIDevice.current.batteryState
                if currentState == .charging || currentState == .full {
                    wasEverCharging = true
                }
                if (lastChargingState == .charging || lastChargingState == .full) && currentState == .unplugged {
                    chargingDisconnectCount += 1
                }
                lastChargingState = currentState

                if remaining <= 0 {
                    finishChargingTest(wasEverCharging: wasEverCharging, store: store, soundHaptics: soundHaptics)
                    break
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    private func finishChargingTest(wasEverCharging: Bool, store: InspectionStore, soundHaptics: SoundHapticsManager) {
        store.clearActiveTest()
        isChargingRunning = false
        chargingProgress = 1.0
        chargingRemainingText = "00:00"

        let status: TestStatus
        if !wasEverCharging {
            status = .failed
            soundHaptics.playFail()
            store.updateResult(
                .chargingStability,
                status: .failed,
                summaryAR: "لم يتم توصيل الشاحن أثناء الاختبار",
                summaryEN: "No charger detected during test"
            )
        } else if chargingDisconnectCount > 0 {
            status = .warning
            soundHaptics.playWarning()
            store.updateResult(
                .chargingStability,
                status: .warning,
                summaryAR: "تذبذب في السوكيت (\(chargingDisconnectCount) فصل)",
                summaryEN: "Socket wobble (\(chargingDisconnectCount) disconnects)"
            )
        } else {
            status = .passed
            soundHaptics.playSuccess()
            store.updateResult(
                .chargingStability,
                status: .passed,
                summaryAR: "الشحن مستقر تماماً خلال 30 ثانية",
                summaryEN: "Charging stable for 30s"
            )
        }

        store.presentExplanation(
            testID: .chargingStability,
            status: status,
            readingText: "Drops: \(chargingDisconnectCount) | Connected: \(wasEverCharging ? "Yes" : "No")",
            whyAR: "تمت مراقبة حالة سوكيت الشحن كل 0.25 ثانية لمدة 30 ثانية.",
            whyEN: "Monitored charging socket connection state every 0.25s for 30 seconds.",
            meaningAR: status == .passed
                ? "سوكيت الشحن وفلاتة الشحن مستقران بدون أي فصل."
                : "يوجد تذبذب أو عدم اتصال؛ افحص نظافة السوكيت أو الكابل أو فلاتة الشحن.",
            meaningEN: status == .passed
                ? "Charging port and flex are stable with zero disconnects."
                : "Socket instability or no charge detected; inspect port cleanliness, cable, or charging flex."
        )
    }

    // MARK: - 5. Analytics & Panic-Full File Parser
    func parseImportedFile(url: URL, store: InspectionStore, soundHaptics: SoundHapticsManager) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed {
                url.stopAccessingSecurityScopedResource()
            }
        }

        guard let data = try? Data(contentsOf: url),
              let content = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .ascii) else {
            soundHaptics.playFail()
            return
        }

        let filename = url.lastPathComponent.lowercased()
        if filename.contains("panic") || content.contains("panicString") || content.contains("macOSPanicString") {
            analyzePanicLog(content: content, store: store, soundHaptics: soundHaptics)
        } else {
            analyzeBatteryAnalytics(content: content, store: store, soundHaptics: soundHaptics)
        }
    }

    private func analyzeBatteryAnalytics(content: String, store: InspectionStore, soundHaptics: SoundHapticsManager) {
        let cycles = extractInt(patterns: [
            #""CycleCount"\s*:\s*(\d+)"#,
            #""last_value_CycleCount"\s*:\s*(\d+)"#,
            #"CycleCount\s*=\s*(\d+)"#
        ], in: content)

        let nominal = extractInt(patterns: [
            #""NominalChargeCapacity"\s*:\s*(\d+)"#,
            #""last_value_NominalChargeCapacity"\s*:\s*(\d+)"#,
            #"NominalChargeCapacity\s*=\s*(\d+)"#
        ], in: content)

        store.cycleCount = cycles
        store.nominalCapacityMah = nominal

        if let cycles, let nominal {
            let designMah = store.detectedSpec?.designBatteryMah ?? 3200
            let healthPct = Int((Double(nominal) / Double(designMah)) * 100.0)
            let isBoostedSuspect = healthPct > 106

            if isBoostedSuspect {
                soundHaptics.playWarning()
                analyticsReportAR = "الدورات: \(cycles) | السعة: \(nominal) mAh (\(healthPct)%) — تحذير: سعة أعلى من الأصلي!"
                analyticsReportEN = "Cycles: \(cycles) | Capacity: \(nominal) mAh (\(healthPct)%) — Warning: Above design!"
                store.updateResult(.analyticsCapacity, status: .warning, summaryAR: analyticsReportAR, summaryEN: analyticsReportEN)
            } else if healthPct < 80 {
                soundHaptics.playWarning()
                analyticsReportAR = "الدورات: \(cycles) | السعة: \(nominal) mAh (\(healthPct)%)"
                analyticsReportEN = "Cycles: \(cycles) | Capacity: \(nominal) mAh (\(healthPct)%)"
                store.updateResult(.analyticsCapacity, status: .warning, summaryAR: analyticsReportAR, summaryEN: analyticsReportEN)
            } else {
                soundHaptics.playSuccess()
                analyticsReportAR = "الدورات: \(cycles) | السعة: \(nominal) mAh (\(healthPct)%)"
                analyticsReportEN = "Cycles: \(cycles) | Capacity: \(nominal) mAh (\(healthPct)%)"
                store.updateResult(.analyticsCapacity, status: .passed, summaryAR: analyticsReportAR, summaryEN: analyticsReportEN)
            }
        } else {
            soundHaptics.playWarning()
            analyticsReportAR = "لم يتم العثور على CycleCount/NominalChargeCapacity في هذا الملف"
            analyticsReportEN = "CycleCount / NominalChargeCapacity not found in file"
            store.updateResult(.analyticsCapacity, status: .warning, summaryAR: analyticsReportAR, summaryEN: analyticsReportEN)
        }
    }

    private func analyzePanicLog(content: String, store: InspectionStore, soundHaptics: SoundHapticsManager) {
        let lower = content.lowercased()
        var causesAR: [String] = []
        var causesEN: [String] = []

        if lower.contains("charging") || lower.contains("hydra") || lower.contains("tristar") || lower.contains("tigris") || lower.contains("prs0") {
            causesAR.append("فلاتة شحن / آي سي شحن")
            causesEN.append("Charging Flex / Charging IC")
        }
        if lower.contains("tg0b") || lower.contains("tg0v") || lower.contains("thermal") || lower.contains("mic1") || lower.contains("sensor") {
            causesAR.append("حساس حرارة / فلاتة باور أو فلاش")
            causesEN.append("Thermal Sensor / Power or Flash Flex")
        }
        if lower.contains("baseband") || lower.contains("bb_") || lower.contains("ice") || lower.contains("mav") {
            causesAR.append("بيس باند / شبكة")
            causesEN.append("Baseband / Cellular")
        }
        if lower.contains("nand") || lower.contains("nvme") || lower.contains("ans2") {
            causesAR.append("ذاكرة NAND / هارد")
            causesEN.append("NAND Storage")
        }
        if causesAR.isEmpty {
            causesAR.append("بوردة / معالج أو ووتش دوج عام")
            causesEN.append("Logic Board / Watchdog Timeout")
        }

        let ar = "تم رصد Panic: " + causesAR.joined(separator: " + ")
        let en = "Panic Detected: " + causesEN.joined(separator: " + ")
        panicReportAR = ar
        panicReportEN = en
        store.panicSummaryAR = ar
        store.panicSummaryEN = en

        soundHaptics.playFail()
        store.updateResult(.panicLogs, status: .failed, summaryAR: ar, summaryEN: en)
    }

    // MARK: - Helpers
    private func currentBatteryPercent() -> Int {
        let raw = UIDevice.current.batteryLevel
        if raw < 0 { return 100 }
        return Int((raw * 100.0).rounded())
    }

    private func formatTime(_ seconds: Double) -> String {
        let s = Int(ceil(seconds))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    private func thermalStateString(_ state: ProcessInfo.ThermalState, isArabic: Bool) -> String {
        switch state {
        case .nominal: return isArabic ? "طبيعية" : "Nominal"
        case .fair: return isArabic ? "دافئة" : "Fair"
        case .serious: return isArabic ? "مرتفعة" : "Serious"
        case .critical: return isArabic ? "حرجة جداً" : "Critical"
        @unknown default: return isArabic ? "غير معروف" : "Unknown"
        }
    }

    private func extractInt(patterns: [String], in text: String) -> Int? {
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
               let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
               match.numberOfRanges > 1,
               let range = Range(match.range(at: 1), in: text),
               let value = Int(text[range]) {
                return value
            }
        }
        return nil
    }
}
