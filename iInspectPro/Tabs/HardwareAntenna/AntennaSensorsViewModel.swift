import Foundation
import CoreBluetooth
import CoreLocation
import CoreMotion
import CoreNFC
import LocalAuthentication
import Network
import AVFoundation
import UIKit

@MainActor
final class AntennaSensorsViewModel: NSObject, ObservableObject, CBCentralManagerDelegate, CLLocationManagerDelegate {
    // 1. Wi-Fi Near vs Far
    @Published var wifiNearSummary = ""
    @Published var wifiFarSummary = ""
    @Published var isWifiTesting = false
    @Published var wifiRemaining = "00:05"

    // 2. Bluetooth BLE RSSI
    @Published var isBLERunning = false
    @Published var bleRemaining = "00:10"
    @Published var bestBLERSSI: Int?
    @Published var bleDeviceName = ""
    private var centralManager: CBCentralManager?
    private var bleTask: Task<Void, Never>?

    // 3. GPS
    @Published var isGPSRunning = false
    @Published var gpsRemaining = "00:10"
    @Published var gpsAccuracyMeters: Double?
    private var locationManager: CLLocationManager?
    private var gpsTask: Task<Void, Never>?

    // 4. Barometer Baseline ΔP
    @Published var isBarometerRunning = false
    @Published var barometerRemaining = "00:08"
    @Published var barometerInstruction = ""
    @Published var pressureDeltaHPa: Double = 0
    private let altimeter = CMAltimeter()
    private var baroTask: Task<Void, Never>?

    // 5. Buttons & Orientation
    @Published var isButtonsRunning = false
    @Published var buttonsRemaining = "00:10"
    @Published var volumeChangedDetected = false
    @Published var orientationsDetected: Set<UIDeviceOrientation> = []
    private var volumeObs: NSKeyValueObservation?
    private var orientationObserver: NSObjectProtocol?
    private var buttonsTask: Task<Void, Never>?

    // 6. NFC & Biometrics & MDM
    @Published var nfcHardwareAvailable = NFCNDEFReaderSession.readingAvailable
    @Published var nfcStatusMessage = ""
    @Published var mdmCleanConfirmed = false
    @Published var icloudCleanConfirmed = false

    func cleanupAll() {
        bleTask?.cancel()
        centralManager?.stopScan()
        isBLERunning = false

        gpsTask?.cancel()
        locationManager?.stopUpdatingLocation()
        isGPSRunning = false

        baroTask?.cancel()
        altimeter.stopRelativeAltitudeUpdates()
        isBarometerRunning = false

        buttonsTask?.cancel()
        volumeObs?.invalidate()
        volumeObs = nil
        if let obs = orientationObserver {
            NotificationCenter.default.removeObserver(obs)
            orientationObserver = nil
        }
        isButtonsRunning = false
    }

    // MARK: - 1. Wi-Fi Near vs Far Test (2-Step: Near 1m then Far 5-7m)
    func runWifiStage(isNear: Bool, store: InspectionStore, soundHaptics: SoundHapticsManager, isArabic: Bool) {
        guard !store.isAnyTestRunning else { return }
        store.startActiveTest(title: InspectionTestID.wifiAntenna.title(isArabic: isArabic)) { [weak self] in
            self?.isWifiTesting = false
        }
        isWifiTesting = true
        soundHaptics.playTap()
        let start = Date()

        Task {
            var latencies: [Double] = []
            var failures = 0
            for _ in 0..<5 {
                if !isWifiTesting {
                    store.clearActiveTest()
                    return
                }
                let t0 = CFAbsoluteTimeGetCurrent()
                if let url = URL(string: "https://captive.apple.com/hotspot-detect.html") {
                    var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 2.5)
                    req.httpMethod = "HEAD"
                    do {
                        _ = try await URLSession.shared.data(for: req)
                        let ms = (CFAbsoluteTimeGetCurrent() - t0) * 1000.0
                        latencies.append(ms)
                    } catch {
                        failures += 1
                    }
                }
                let rem = max(0, 5.0 - Date().timeIntervalSince(start))
                wifiRemaining = String(format: "00:%02d", Int(ceil(rem)))
                try? await Task.sleep(nanoseconds: 350_000_000)
            }

            store.clearActiveTest()
            isWifiTesting = false
            wifiRemaining = "00:00"
            let avgPing = latencies.isEmpty ? 999 : Int(latencies.reduce(0, +) / Double(latencies.count))
            let jitter = latencies.count >= 2 ? Int((latencies.max()! - latencies.min()!)) : 0
            let lossPct = Int((Double(failures) / 5.0) * 100.0)
            let summary = "Ping \(avgPing)ms | Jitter \(jitter)ms | Loss \(lossPct)%"

            if isNear {
                wifiNearSummary = summary
                soundHaptics.playTap()
                store.updateResult(
                    .wifiAntenna,
                    status: .warning,
                    summaryAR: "قيد الاستكمال (الخطوة 1/2: \(summary)) — أكمل فحص البُعد 6م",
                    summaryEN: "In Progress (Step 1/2: \(summary)) — Run Far 6m check"
                )
            } else {
                wifiFarSummary = summary
                let status: TestStatus = (!latencies.isEmpty && lossPct <= 20) ? .passed : .failed
                if status == .passed {
                    soundHaptics.playSuccess()
                    store.updateResult(
                        .wifiAntenna,
                        status: .passed,
                        summaryAR: "الوايفاي سليم قريب وبعيد (\(summary))",
                        summaryEN: "Wi-Fi OK Near & Far (\(summary))"
                    )
                } else {
                    soundHaptics.playFail()
                    store.updateResult(
                        .wifiAntenna,
                        status: .failed,
                        summaryAR: "ضعف إشارة الوايفاي عن بُعد (\(summary))",
                        summaryEN: "Wi-Fi Weak at Range (\(summary))"
                    )
                }
                store.presentExplanation(
                    testID: .wifiAntenna,
                    status: status,
                    readingText: "Near: \(wifiNearSummary) | Far: \(summary)",
                    whyAR: "تم قياس زمن الاستجابة وفقدان الحزم (Packet Loss) بالقرب من الراوتر ثم على بُعد 5-7 أمتار.",
                    whyEN: "Measured Wi-Fi ping, jitter, and packet loss near router (1m) and at range (5-7m).",
                    meaningAR: status == .passed
                        ? "أنتنة الوايفاي تستقبل الإشارة بقوة وثبات حتى مع البُعد."
                        : "الإشارة تضعف أو تفصل عند البُعد؛ احتمال تلف في كابل أو أنتنة الوايفاي.",
                    meaningEN: status == .passed
                        ? "Wi-Fi antenna maintains strong stable signal at range."
                        : "Signal degrades at range; possible Wi-Fi antenna/flex fault."
                )
            }
        }
    }

    // MARK: - 2. Bluetooth BLE RSSI (10s)
    func startBLETest(store: InspectionStore, soundHaptics: SoundHapticsManager, isArabic: Bool) {
        guard !store.isAnyTestRunning else { return }
        bleTask?.cancel()
        store.startActiveTest(title: InspectionTestID.bluetoothRSSI.title(isArabic: isArabic)) { [weak self] in
            self?.cleanupAll()
        }
        isBLERunning = true
        bestBLERSSI = nil
        bleDeviceName = ""
        soundHaptics.playTap()

        centralManager = CBCentralManager(delegate: self, queue: nil)
        let total = 10.0
        let start = Date()

        bleTask = Task {
            while !Task.isCancelled {
                let rem = max(0, total - Date().timeIntervalSince(start))
                bleRemaining = String(format: "00:%02d", Int(ceil(rem)))
                if rem <= 0 {
                    centralManager?.stopScan()
                    store.clearActiveTest()
                    isBLERunning = false
                    let status: TestStatus = bestBLERSSI != nil ? .passed : .warning
                    if let rssi = bestBLERSSI {
                        soundHaptics.playSuccess()
                        store.updateResult(
                            .bluetoothRSSI,
                            status: .passed,
                            summaryAR: "البلوتوث سليم (أقوى إشارة: \(rssi) dBm)",
                            summaryEN: "BLE OK (Best RSSI: \(rssi) dBm)"
                        )
                    } else {
                        soundHaptics.playWarning()
                        store.updateResult(
                            .bluetoothRSSI,
                            status: .warning,
                            summaryAR: "لم تُرصد أجهزة BLE قريبة أو البلوتوث مغلق",
                            summaryEN: "No nearby BLE devices or BT off"
                        )
                    }
                    store.presentExplanation(
                        testID: .bluetoothRSSI,
                        status: status,
                        readingText: bestBLERSSI != nil ? "Best RSSI: \(bestBLERSSI!) dBm (\(bleDeviceName))" : "No BLE devices found",
                        whyAR: "تم مسح إشارات البلوتوث القريبة لمدة 10 ثواني لقياس حساسية الاستقبال.",
                        whyEN: "Scanned nearby BLE advertisements for 10 seconds to measure antenna sensitivity.",
                        meaningAR: status == .passed ? "أنتنة البلوتوث تستقبل الإشارات بشكل طبيعي." : "تأكد من تفعيل البلوتوث ووجود جهاز قريب.",
                        meaningEN: status == .passed ? "Bluetooth antenna receives signals normally." : "Ensure Bluetooth is enabled and a BLE device is nearby."
                    )
                    break
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn {
            central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
        }
    }

    nonisolated func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let val = RSSI.intValue
        guard val < 0 && val > -110 else { return }
        let name = peripheral.name ?? "BLE Device"
        Task { @MainActor in
            if self.bestBLERSSI == nil || val > self.bestBLERSSI! {
                self.bestBLERSSI = val
                self.bleDeviceName = name
            }
        }
    }

    // MARK: - 3. GPS Antenna (10s)
    func startGPSTest(store: InspectionStore, soundHaptics: SoundHapticsManager, isArabic: Bool) {
        guard !store.isAnyTestRunning else { return }
        gpsTask?.cancel()
        store.startActiveTest(title: InspectionTestID.gpsAntenna.title(isArabic: isArabic)) { [weak self] in
            self?.cleanupAll()
        }
        isGPSRunning = true
        gpsAccuracyMeters = nil
        soundHaptics.playTap()

        let mgr = CLLocationManager()
        mgr.delegate = self
        mgr.desiredAccuracy = kCLLocationAccuracyBest
        mgr.requestWhenInUseAuthorization()
        mgr.startUpdatingLocation()
        locationManager = mgr

        let total = 10.0
        let start = Date()
        gpsTask = Task {
            while !Task.isCancelled {
                let rem = max(0, total - Date().timeIntervalSince(start))
                gpsRemaining = String(format: "00:%02d", Int(ceil(rem)))
                if rem <= 0 {
                    mgr.stopUpdatingLocation()
                    store.clearActiveTest()
                    isGPSRunning = false
                    let status: TestStatus
                    if let acc = gpsAccuracyMeters {
                        status = acc <= 35 ? .passed : .warning
                        let accStr = String(format: "%.1f", acc)
                        soundHaptics.playSuccess()
                        store.updateResult(
                            .gpsAntenna,
                            status: status,
                            summaryAR: "GPS متصل (دقة ±\(accStr) متر)",
                            summaryEN: "GPS Locked (±\(accStr)m accuracy)"
                        )
                    } else {
                        status = .warning
                        soundHaptics.playWarning()
                        store.updateResult(
                            .gpsAntenna,
                            status: .warning,
                            summaryAR: "تعذر التقاط إشارة GPS في المكان المغلق",
                            summaryEN: "No GPS fix (try near window)"
                        )
                    }
                    store.presentExplanation(
                        testID: .gpsAntenna,
                        status: status,
                        readingText: gpsAccuracyMeters != nil ? String(format: "Accuracy: ±%.1f m", gpsAccuracyMeters!) : "No GPS Fix",
                        whyAR: "تم طلب تحديد الموقع الدقيق عبر الأقمار الصناعية لمدة 10 ثواني.",
                        whyEN: "Requested high-accuracy GPS fix for 10 seconds.",
                        meaningAR: status == .passed ? "أنتنة الـ GPS تلتقط الموقع بدقة عالية." : "الإشارة ضعيفة داخل المحل؛ جرّب عند الباب أو النافذة.",
                        meaningEN: status == .passed ? "GPS antenna locks accurately." : "Weak indoor GPS; test near a window or doorway."
                    )
                    break
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last, loc.horizontalAccuracy >= 0 else { return }
        let acc = loc.horizontalAccuracy
        Task { @MainActor in
            self.gpsAccuracyMeters = acc
        }
    }

    // MARK: - 4. CoreNFC & Shortcuts Quick Check
    func openShortcutsApp() {
        if let url = URL(string: "shortcuts://") {
            UIApplication.shared.open(url)
        }
    }

    func markNFCResult(passed: Bool, store: InspectionStore, soundHaptics: SoundHapticsManager) {
        if passed {
            soundHaptics.playSuccess()
            store.updateResult(
                .wirelessNFC,
                status: .passed,
                summaryAR: "الـ NFC والشحن اللاسلكي يعملان بنجاح",
                summaryEN: "NFC & Wireless Charging Working"
            )
            store.presentExplanation(
                testID: .wirelessNFC,
                status: .passed,
                readingText: "NFC Confirmed Working",
                whyAR: "تم التحقق من استجابة قارئ NFC مع بطاقة أو هاتف قريب.",
                whyEN: "NFC reader response verified with nearby tag/card.",
                meaningAR: "ملف الـ NFC والشحن اللاسلكي في الظهر سليمان.",
                meaningEN: "NFC coil and wireless charging back flex are working."
            )
        } else {
            soundHaptics.playFail()
            store.updateResult(
                .wirelessNFC,
                status: .failed,
                summaryAR: "الـ NFC فاصل / لا يستجيب",
                summaryEN: "NFC Not Responding"
            )
            store.presentExplanation(
                testID: .wirelessNFC,
                status: .failed,
                readingText: "NFC Failed",
                whyAR: "لم يستجب قارئ NFC عند تقريب البطاقة.",
                whyEN: "NFC reader did not respond to nearby tag.",
                meaningAR: "احتمال قطع في فلاتة الـ NFC أو تغيير الظهر بقطع غير أصلية.",
                meaningEN: "Possible NFC antenna flex damage or aftermarket back glass."
            )
        }
    }

    // MARK: - 5. Barometer Baseline ΔP Seal Indicator (8s: 2s Baseline + 6s Squeeze)
    func startBarometerTest(store: InspectionStore, soundHaptics: SoundHapticsManager, isArabic: Bool) {
        guard !store.isAnyTestRunning else { return }
        baroTask?.cancel()
        guard CMAltimeter.isRelativeAltitudeAvailable() else {
            soundHaptics.playWarning()
            store.updateResult(
                .barometerSeal,
                status: .warning,
                summaryAR: "البارومتر غير متاح على هذا الجهاز",
                summaryEN: "Barometer unavailable"
            )
            return
        }

        store.startActiveTest(title: InspectionTestID.barometerSeal.title(isArabic: isArabic)) { [weak self] in
            self?.cleanupAll()
        }
        isBarometerRunning = true
        pressureDeltaHPa = 0
        barometerInstruction = isArabic
            ? "الخطوة 1 من 2: ثبّت الجهاز بدون لمس لقياس ضغط الأساس..."
            : "Step 1 of 2: Hold device steady to measure baseline pressure..."

        var baselineSamples: [Double] = []
        var baselineP: Double?
        var maxP: Double?
        let start = Date()
        soundHaptics.playTap()

        altimeter.startRelativeAltitudeUpdates(to: .main) { [weak self] data, _ in
            guard let self, let data else { return }
            let pHPa = data.pressure.doubleValue * 10.0 // kPa -> hPa
            let elapsed = Date().timeIntervalSince(start)
            if elapsed < 2.0 {
                baselineSamples.append(pHPa)
            } else {
                if baselineP == nil && !baselineSamples.isEmpty {
                    baselineP = baselineSamples.reduce(0, +) / Double(baselineSamples.count)
                }
                if let base = baselineP {
                    maxP = max(maxP ?? base, pHPa)
                    self.pressureDeltaHPa = max(0, (maxP ?? base) - base)
                }
            }
        }

        let total = 8.0
        baroTask = Task {
            while !Task.isCancelled {
                let elapsed = Date().timeIntervalSince(start)
                let rem = max(0, total - elapsed)
                barometerRemaining = String(format: "00:%02d", Int(ceil(rem)))

                if elapsed >= 2.0 {
                    barometerInstruction = isArabic
                        ? "الخطوة 2 من 2: تأكد من غلق درج الشريحة واضغط ضغطة متوسطة في منتصف الشاشة لمدة 3 ثواني"
                        : "Step 2 of 2: Ensure SIM tray is closed & press firmly on screen center for 3s"
                }

                if rem <= 0 {
                    altimeter.stopRelativeAltitudeUpdates()
                    store.clearActiveTest()
                    isBarometerRunning = false
                    let delta = pressureDeltaHPa
                    let deltaStr = String(format: "%.2f", delta)

                    let status: TestStatus
                    if delta >= 0.8 {
                        status = .passed
                        soundHaptics.playSuccess()
                        store.updateResult(
                            .barometerSeal,
                            status: .passed,
                            summaryAR: "عزل ضغط سليم (ΔP = \(deltaStr) hPa)",
                            summaryEN: "Good Pressure Seal (ΔP = \(deltaStr) hPa)"
                        )
                    } else if delta >= 0.3 {
                        status = .warning
                        soundHaptics.playWarning()
                        store.updateResult(
                            .barometerSeal,
                            status: .warning,
                            summaryAR: "عزل ضغط جزئي (ΔP = \(deltaStr) hPa)",
                            summaryEN: "Partial Seal (ΔP = \(deltaStr) hPa)"
                        )
                    } else {
                        status = .warning
                        soundHaptics.playWarning()
                        store.updateResult(
                            .barometerSeal,
                            status: .warning,
                            summaryAR: "لا يوجد عزل هوائي ملحوظ (ΔP = \(deltaStr) hPa)",
                            summaryEN: "No noticeable air seal (ΔP = \(deltaStr) hPa)"
                        )
                    }

                    store.presentExplanation(
                        testID: .barometerSeal,
                        status: status,
                        readingText: "ΔP = \(deltaStr) hPa",
                        whyAR: "تم قياس ضغط الأساس (Baseline) أول ثانيتين ثم حساب فرق الضغط (ΔP) أثناء الضغط على منتصف الشاشة.",
                        whyEN: "Measured 2s baseline pressure then calculated ΔP (hPa) during center screen press.",
                        meaningAR: delta >= 0.8
                            ? "ارتفاع الضغط ≥ 0.8 hPa يدل على تماسك لاصق الشاشة/العزل الهوائي (مؤشر تقريبي فقط)."
                            : "انخفاض فرق الضغط (< 0.3 hPa) قد يشير لفتح الجهاز سابقاً أو ضعف لاصق الشاشة (مؤشر تقريبي).",
                        meaningEN: delta >= 0.8
                            ? "ΔP ≥ 0.8 hPa indicates intact internal air seal (approximate indicator only)."
                            : "Low ΔP (< 0.3 hPa) may indicate prior opening or worn adhesive seal (approximate)."
                    )
                    break
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    // MARK: - 6. Volume Buttons, 4-Way Orientation & Taptic (10s)
    func startButtonsAndOrientationTest(store: InspectionStore, soundHaptics: SoundHapticsManager, isArabic: Bool) {
        guard !store.isAnyTestRunning else { return }
        buttonsTask?.cancel()
        store.startActiveTest(title: InspectionTestID.buttonsAndSensors.title(isArabic: isArabic)) { [weak self] in
            self?.cleanupAll()
        }
        isButtonsRunning = true
        volumeChangedDetected = false
        orientationsDetected = [UIDevice.current.orientation]
        soundHaptics.playTap()

        do {
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {}

        volumeObs = AVAudioSession.sharedInstance().observe(\.outputVolume, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in
                self?.volumeChangedDetected = true
                soundHaptics.playTick()
            }
        }

        UIDevice.current.beginGeneratingDeviceOrientationNotifications()
        orientationObserver = NotificationCenter.default.addObserver(
            forName: UIDevice.orientationDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                let o = UIDevice.current.orientation
                if o.isValidInterfaceOrientation {
                    self?.orientationsDetected.insert(o)
                }
            }
        }

        let total = 10.0
        let start = Date()
        buttonsTask = Task {
            while !Task.isCancelled {
                let rem = max(0, total - Date().timeIntervalSince(start))
                buttonsRemaining = String(format: "00:%02d", Int(ceil(rem)))
                if rem <= 0 {
                    volumeObs?.invalidate()
                    volumeObs = nil
                    if let obs = orientationObserver {
                        NotificationCenter.default.removeObserver(obs)
                        orientationObserver = nil
                    }
                    store.clearActiveTest()
                    isButtonsRunning = false
                    let volOK = volumeChangedDetected
                    let oriCount = orientationsDetected.count
                    let status: TestStatus = volOK ? .passed : .warning
                    if status == .passed {
                        soundHaptics.playSuccess()
                        store.updateResult(
                            .buttonsAndSensors,
                            status: .passed,
                            summaryAR: "الأزرار تعمل | دوران: \(oriCount) اتجاهات",
                            summaryEN: "Volume Buttons OK | \(oriCount) orientations"
                        )
                    } else {
                        soundHaptics.playWarning()
                        store.updateResult(
                            .buttonsAndSensors,
                            status: .warning,
                            summaryAR: "لم يُرصد ضغط أزرار الصوت | دوران: \(oriCount)",
                            summaryEN: "No volume press | \(oriCount) orientations"
                        )
                    }
                    store.presentExplanation(
                        testID: .buttonsAndSensors,
                        status: status,
                        readingText: "Volume: \(volOK ? "OK" : "Untriggered") | Orientations: \(oriCount)",
                        whyAR: "تمت مراقبة أزرار الصوت وحساس الجيروسكوب/الدوران لمدة 10 ثواني.",
                        whyEN: "Monitored volume buttons and device orientation sensor for 10 seconds.",
                        meaningAR: status == .passed ? "الأزرار وحساس الدوران يستجيبان بشكل طبيعي." : "اضغط أزرار الصوت وقم بتدوير الجهاز أثناء الاختبار.",
                        meaningEN: status == .passed ? "Buttons and orientation sensors respond properly." : "Press volume keys and rotate device during the 10s window."
                    )
                    break
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    // MARK: - 7. Face ID / Touch ID
    func testBiometrics(store: InspectionStore, soundHaptics: SoundHapticsManager, isArabic: Bool) {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            soundHaptics.playFail()
            store.updateResult(
                .biometrics,
                status: .failed,
                summaryAR: "Face ID / Touch ID غير متاح أو غير مفعل",
                summaryEN: "Biometrics unavailable or not enrolled"
            )
            return
        }

        let reason = isArabic ? "التحقق من سلامة حساس Face ID / Touch ID" : "Verify Face ID / Touch ID hardware"
        context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason) { success, _ in
            Task { @MainActor in
                if success {
                    soundHaptics.playSuccess()
                    store.updateResult(
                        .biometrics,
                        status: .passed,
                        summaryAR: "البصمة / Face ID تعمل بنجاح",
                        summaryEN: "Biometrics verified OK"
                    )
                } else {
                    soundHaptics.playFail()
                    store.updateResult(
                        .biometrics,
                        status: .failed,
                        summaryAR: "فشل التحقق من Face ID / Touch ID",
                        summaryEN: "Biometrics verification failed"
                    )
                }
            }
        }
    }
}
