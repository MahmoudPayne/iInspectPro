import Foundation
import UIKit
import QuartzCore

@MainActor
final class DisplayTouchViewModel: ObservableObject {
    // 1. Refresh Rate (CADisplayLink)
    @Published var isMeasuringHz = false
    @Published var hzRemainingText = "00:05"
    @Published var currentMeasuredHz: Int = 0
    @Published var peakMeasuredHz: Int = 0
    @Published var avgMeasuredHz: Int = 0
    @Published var screenMaxFPS: Int = UIScreen.main.maximumFramesPerSecond
    @Published var hzWarningAlert = false

    private var displayLink: CADisplayLink?
    private var frameCount = 0
    private var lastSampleTime: CFTimeInterval = 0
    private var hzTimerTask: Task<Void, Never>?
    private var hzSamples: [Int] = []

    // 2. Proximity Sensor
    @Published var isProximityRunning = false
    @Published var proximityRemainingText = "00:10"
    @Published var proximityTriggeredCount = 0
    private var proximityTask: Task<Void, Never>?
    private var proximityObserver: NSObjectProtocol?

    // Brightness Backup
    private var savedBrightness: CGFloat?

    func cleanupAll() {
        stopDisplayLink()
        hzTimerTask?.cancel()
        hzTimerTask = nil
        isMeasuringHz = false

        stopProximity()
        restoreBrightness()
    }

    // MARK: - 1. Refresh Rate (CADisplayLink with ProMotion Range, 5s Auto-Timer)
    func startRefreshRateTest(store: InspectionStore, soundHaptics: SoundHapticsManager, isArabic: Bool) {
        guard !store.isAnyTestRunning else { return }
        stopDisplayLink()
        hzTimerTask?.cancel()
        store.startActiveTest(title: InspectionTestID.refreshRate.title(isArabic: isArabic)) { [weak self] in
            self?.cleanupAll()
        }

        isMeasuringHz = true
        hzWarningAlert = false
        frameCount = 0
        lastSampleTime = 0
        currentMeasuredHz = 0
        peakMeasuredHz = 0
        avgMeasuredHz = 0
        hzSamples = []
        screenMaxFPS = UIScreen.main.maximumFramesPerSecond
        soundHaptics.playTap()

        let link = CADisplayLink(target: self, selector: #selector(handleDisplayLink(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        displayLink = link

        let total = 5.0
        let startDate = Date()

        hzTimerTask = Task {
            while !Task.isCancelled {
                let elapsed = Date().timeIntervalSince(startDate)
                let remaining = max(0, total - elapsed)
                hzRemainingText = String(format: "00:%02d", Int(ceil(remaining)))

                if remaining <= 0 {
                    finishRefreshRateTest(store: store, soundHaptics: soundHaptics)
                    break
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    @objc private func handleDisplayLink(_ link: CADisplayLink) {
        if lastSampleTime == 0 {
            lastSampleTime = link.timestamp
            return
        }
        frameCount += 1
        let dt = link.timestamp - lastSampleTime
        if dt >= 0.25 {
            let fps = Int((Double(frameCount) / dt).rounded())
            currentMeasuredHz = fps
            hzSamples.append(fps)
            peakMeasuredHz = max(peakMeasuredHz, fps)
            if !hzSamples.isEmpty {
                avgMeasuredHz = hzSamples.reduce(0, +) / hzSamples.count
            }
            frameCount = 0
            lastSampleTime = link.timestamp
        }
    }

    private func finishRefreshRateTest(store: InspectionStore, soundHaptics: SoundHapticsManager) {
        stopDisplayLink()
        store.clearActiveTest()
        isMeasuringHz = false
        hzRemainingText = "00:00"

        let peak = max(peakMeasuredHz, currentMeasuredHz)
        let avg = avgMeasuredHz > 0 ? avgMeasuredHz : peak
        peakMeasuredHz = peak
        avgMeasuredHz = avg
        store.measuredRefreshRateHz = peak

        let expectedHz = store.detectedSpec?.refreshRateHz ?? screenMaxFPS
        let isPro = expectedHz >= 120

        let finalStatus: TestStatus
        if isPro {
            if peak >= 110 {
                finalStatus = .passed
                hzWarningAlert = false
                soundHaptics.playSuccess()
                store.updateResult(
                    .refreshRate,
                    status: .passed,
                    summaryAR: "ProMotion سليم: Peak \(peak)Hz | Avg \(avg)Hz (Max \(screenMaxFPS)Hz)",
                    summaryEN: "ProMotion OK: Peak \(peak)Hz | Avg \(avg)Hz (Max \(screenMaxFPS)Hz)"
                )
            } else {
                finalStatus = .failed
                hzWarningAlert = true
                soundHaptics.playFail()
                store.updateResult(
                    .refreshRate,
                    status: .failed,
                    summaryAR: "إنذار: Peak \(peak)Hz والموديل 120Hz (احتمال شاشة تجارية!)",
                    summaryEN: "ALERT: Peak \(peak)Hz on 120Hz Pro model (Possible Aftermarket Display!)"
                )
            }
        } else {
            if peak >= 55 {
                finalStatus = .passed
                hzWarningAlert = false
                soundHaptics.playSuccess()
                store.updateResult(
                    .refreshRate,
                    status: .passed,
                    summaryAR: "مطابق للأصل: Peak \(peak)Hz | Avg \(avg)Hz",
                    summaryEN: "Native OK: Peak \(peak)Hz | Avg \(avg)Hz"
                )
            } else {
                finalStatus = .failed
                hzWarningAlert = true
                soundHaptics.playFail()
                store.updateResult(
                    .refreshRate,
                    status: .failed,
                    summaryAR: "انخفاض تردد غير طبيعي: \(peak)Hz",
                    summaryEN: "Low refresh rate: \(peak)Hz"
                )
            }
        }

        store.presentExplanation(
            testID: .refreshRate,
            status: finalStatus,
            readingText: "Peak: \(peak) Hz | Avg: \(avg) Hz (Native: \(expectedHz) Hz)",
            whyAR: "تم قياس معدل تحديث الإطارات الفعلي عبر CADisplayLink مع عنصر متحرك لإجبار ProMotion على أقصى تردد.",
            whyEN: "Measured actual frame rate via CADisplayLink with active motion to trigger ProMotion peak refresh.",
            meaningAR: finalStatus == .passed
                ? "تردد الشاشة مطابق للمواصفات الأصلية (شاشة أصلية)."
                : "الشاشة لم تصل لتردد 120Hz؛ احتمال كبير أن الشاشة متغيرة لشاشة تجارية 60Hz.",
            meaningEN: finalStatus == .passed
                ? "Refresh rate matches native Apple hardware specs."
                : "Display failed to reach 120Hz; high likelihood of an aftermarket 60Hz replacement panel."
        )
    }

    private func stopDisplayLink() {
        displayLink?.invalidate()
        displayLink = nil
    }

    // MARK: - 2. Brightness Helpers
    func saveAndMaximizeBrightness() {
        if savedBrightness == nil {
            savedBrightness = UIScreen.main.brightness
        }
        UIScreen.main.brightness = 1.0
    }

    func restoreBrightness() {
        if let saved = savedBrightness {
            UIScreen.main.brightness = saved
            savedBrightness = nil
        }
    }

    // MARK: - 3. Proximity Sensor (10s Auto-Timer)
    func startProximityTest(store: InspectionStore, soundHaptics: SoundHapticsManager, isArabic: Bool) {
        guard !store.isAnyTestRunning else { return }
        stopProximity()
        store.startActiveTest(title: InspectionTestID.proximitySensor.title(isArabic: isArabic)) { [weak self] in
            self?.stopProximity()
        }
        isProximityRunning = true
        proximityTriggeredCount = 0
        UIDevice.current.isProximityMonitoringEnabled = true
        soundHaptics.playTap()

        proximityObserver = NotificationCenter.default.addObserver(
            forName: UIDevice.proximityStateDidChangeNotification,
            object: UIDevice.current,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if UIDevice.current.proximityState {
                    self.proximityTriggeredCount += 1
                    soundHaptics.playTick()
                }
            }
        }

        let total = 10.0
        let startDate = Date()
        proximityTask = Task {
            while !Task.isCancelled {
                let elapsed = Date().timeIntervalSince(startDate)
                let remaining = max(0, total - elapsed)
                proximityRemainingText = String(format: "00:%02d", Int(ceil(remaining)))
                if remaining <= 0 {
                    finishProximityTest(store: store, soundHaptics: soundHaptics)
                    break
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    private func finishProximityTest(store: InspectionStore, soundHaptics: SoundHapticsManager) {
        let count = proximityTriggeredCount
        stopProximity()
        store.clearActiveTest()
        proximityRemainingText = "00:00"

        let status: TestStatus = count > 0 ? .passed : .failed
        if status == .passed {
            soundHaptics.playSuccess()
            store.updateResult(
                .proximitySensor,
                status: .passed,
                summaryAR: "الحساس يعمل (\(count) استجابة)",
                summaryEN: "Sensor working (\(count) triggers)"
            )
        } else {
            soundHaptics.playFail()
            store.updateResult(
                .proximitySensor,
                status: .failed,
                summaryAR: "لم يستجب الحساس خلال 10 ثواني",
                summaryEN: "No proximity trigger detected in 10s"
            )
        }

        store.presentExplanation(
            testID: .proximitySensor,
            status: status,
            readingText: "Triggers: \(count)",
            whyAR: "تم تفعيل مراقبة حساس التقارب أعلى الشاشة لمدة 10 ثواني.",
            whyEN: "Monitored top proximity sensor state for 10 seconds.",
            meaningAR: status == .passed
                ? "حساس المكالمات يعمل ويغلق الشاشة عند تقريب الأذن بشكل سليم."
                : "الحساس لم يستجب؛ قد يكون هناك تلف في فلاتة السماعة العلوية أو عائق فوق الحساس.",
            meaningEN: status == .passed
                ? "Proximity sensor works properly during calls."
                : "No sensor response; check earpiece flex or screen protector obstruction."
        )
    }

    func stopProximity() {
        proximityTask?.cancel()
        proximityTask = nil
        if let observer = proximityObserver {
            NotificationCenter.default.removeObserver(observer)
            proximityObserver = nil
        }
        UIDevice.current.isProximityMonitoringEnabled = false
        isProximityRunning = false
    }
}
