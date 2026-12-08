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
    func startRefreshRateTest(store: InspectionStore, soundHaptics: SoundHapticsManager) {
        stopDisplayLink()
        hzTimerTask?.cancel()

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
        isMeasuringHz = false
        hzRemainingText = "00:00"

        let peak = max(peakMeasuredHz, currentMeasuredHz)
        let avg = avgMeasuredHz > 0 ? avgMeasuredHz : peak
        peakMeasuredHz = peak
        avgMeasuredHz = avg
        store.measuredRefreshRateHz = peak

        let expectedHz = store.detectedSpec?.refreshRateHz ?? screenMaxFPS
        let isPro = expectedHz >= 120

        if isPro {
            if peak >= 110 {
                hzWarningAlert = false
                soundHaptics.playSuccess()
                store.updateResult(
                    .refreshRate,
                    status: .passed,
                    summaryAR: "ProMotion سليم: Peak \(peak)Hz | Avg \(avg)Hz (Max \(screenMaxFPS)Hz)",
                    summaryEN: "ProMotion OK: Peak \(peak)Hz | Avg \(avg)Hz (Max \(screenMaxFPS)Hz)"
                )
            } else {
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
                hzWarningAlert = false
                soundHaptics.playSuccess()
                store.updateResult(
                    .refreshRate,
                    status: .passed,
                    summaryAR: "مطابق للأصل: Peak \(peak)Hz | Avg \(avg)Hz",
                    summaryEN: "Native OK: Peak \(peak)Hz | Avg \(avg)Hz"
                )
            } else {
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
    func startProximityTest(store: InspectionStore, soundHaptics: SoundHapticsManager) {
        stopProximity()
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
        proximityRemainingText = "00:00"

        if count > 0 {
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
