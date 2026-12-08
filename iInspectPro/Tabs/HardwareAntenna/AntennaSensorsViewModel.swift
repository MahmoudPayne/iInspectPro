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

    // 4. Barometer
    @Published var isBarometerRunning = false
    @Published var barometerRemaining = "00:08"
    @Published var pressureDeltaKPa: Double = 0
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

    // MARK: - 1. Wi-Fi Near vs Far Test (5s each stage)
    func runWifiStage(isNear: Bool, store: InspectionStore, soundHaptics: SoundHapticsManager) {
        isWifiTesting = true
        soundHaptics.playTap()
        let start = Date()

        Task {
            var latencies: [Double] = []
            var failures = 0
            for _ in 0..<5 {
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

            isWifiTesting = false
            wifiRemaining = "00:00"
            let avgPing = latencies.isEmpty ? 999 : Int(latencies.reduce(0, +) / Double(latencies.count))
            let jitter = latencies.count >= 2 ? Int((latencies.max()! - latencies.min()!)) : 0
            let lossPct = Int((Double(failures) / 5.0) * 100.0)
            let summary = "Ping \(avgPing)ms | Jitter \(jitter)ms | Loss \(lossPct)%"

            if isNear {
                wifiNearSummary = summary
            } else {
                wifiFarSummary = summary
            }

            if !latencies.isEmpty && lossPct <= 20 {
                soundHaptics.playSuccess()
                store.updateResult(
                    .wifiAntenna,
                    status: .passed,
                    summaryAR: "الوايفاي سليم (\(summary))",
                    summaryEN: "Wi-Fi OK (\(summary))"
                )
            } else {
                soundHaptics.playFail()
                store.updateResult(
                    .wifiAntenna,
                    status: .failed,
                    summaryAR: "ضعف أو فقدان إشارة الوايفاي (\(summary))",
                    summaryEN: "Wi-Fi Weak/Loss (\(summary))"
                )
            }
        }
    }

    // MARK: - 2. Bluetooth BLE RSSI (10s)
    func startBLETest(store: InspectionStore, soundHaptics: SoundHapticsManager) {
        bleTask?.cancel()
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
                    isBLERunning = false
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
    func startGPSTest(store: InspectionStore, soundHaptics: SoundHapticsManager) {
        gpsTask?.cancel()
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
                    isGPSRunning = false
                    if let acc = gpsAccuracyMeters {
                        let accStr = String(format: "%.1f", acc)
                        soundHaptics.playSuccess()
                        store.updateResult(
                            .gpsAntenna,
                            status: acc <= 35 ? .passed : .warning,
                            summaryAR: "GPS متصل (دقة ±\(accStr) متر)",
                            summaryEN: "GPS Locked (±\(accStr)m accuracy)"
                        )
                    } else {
                        soundHaptics.playWarning()
                        store.updateResult(
                            .gpsAntenna,
                            status: .warning,
                            summaryAR: "تعذر التقاط إشارة GPS في المكان المغلق",
                            summaryEN: "No GPS fix (try near window)"
                        )
                    }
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

    // MARK: - 4. CoreNFC & Wireless Check (Safe for LiveContainer)
    func checkNFCAvailability(store: InspectionStore, soundHaptics: SoundHapticsManager, isArabic: Bool) {
        soundHaptics.playTap()
        if NFCNDEFReaderSession.readingAvailable {
            nfcStatusMessage = isArabic ? "هاردوير NFC متاح وجاهز" : "NFC Hardware Available"
            soundHaptics.playSuccess()
            store.updateResult(
                .wirelessNFC,
                status: .passed,
                summaryAR: "NFC متاح + جاهز لاختبار الشحن اللاسلكي",
                summaryEN: "CoreNFC Available + Wireless Ready"
            )
        } else {
            nfcStatusMessage = isArabic
                ? "مقيد داخل LiveContainer (بدون Entitlements) — اختبر الدفع/الشحن يدوياً"
                : "Restricted inside LiveContainer (No NFC Entitlement) — verify manually"
            soundHaptics.playWarning()
            store.updateResult(
                .wirelessNFC,
                status: .warning,
                summaryAR: "NFC مقيد بالـ Sandbox (LiveContainer) — فحص يدوي",
                summaryEN: "NFC Sandbox-restricted (LiveContainer)"
            )
        }
    }

    // MARK: - 5. Barometer Seal Indicator (8s)
    func startBarometerTest(store: InspectionStore, soundHaptics: SoundHapticsManager) {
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

        isBarometerRunning = true
        pressureDeltaKPa = 0
        var minP: Double?
        var maxP: Double?
        soundHaptics.playTap()

        altimeter.startRelativeAltitudeUpdates(to: .main) { [weak self] data, _ in
            guard let self, let data else { return }
            let p = data.pressure.doubleValue
            minP = min(minP ?? p, p)
            maxP = max(maxP ?? p, p)
            self.pressureDeltaKPa = (maxP ?? p) - (minP ?? p)
        }

        let total = 8.0
        let start = Date()
        baroTask = Task {
            while !Task.isCancelled {
                let rem = max(0, total - Date().timeIntervalSince(start))
                barometerRemaining = String(format: "00:%02d", Int(ceil(rem)))
                if rem <= 0 {
                    altimeter.stopRelativeAltitudeUpdates()
                    isBarometerRunning = false
                    let delta = String(format: "%.4f", pressureDeltaKPa)
                    soundHaptics.playSuccess()
                    store.updateResult(
                        .barometerSeal,
                        status: .passed,
                        summaryAR: "تغير الضغط: \(delta) kPa (مؤشر تقريبي للعزل)",
                        summaryEN: "Pressure delta: \(delta) kPa (Approx seal indicator)"
                    )
                    break
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    // MARK: - 6. Volume Buttons, 4-Way Orientation & Taptic (10s)
    func startButtonsAndOrientationTest(store: InspectionStore, soundHaptics: SoundHapticsManager) {
        buttonsTask?.cancel()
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
                    isButtonsRunning = false
                    let volOK = volumeChangedDetected
                    let oriCount = orientationsDetected.count
                    if volOK {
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
