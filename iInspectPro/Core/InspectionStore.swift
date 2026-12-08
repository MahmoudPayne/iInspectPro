import Foundation
import SwiftUI

enum TestStatus: String, Codable {
    case notTested
    case passed
    case warning
    case failed

    var iconName: String {
        switch self {
        case .notTested: return "circle.dashed"
        case .passed: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .failed: return "xmark.octagon.fill"
        }
    }

    var color: Color {
        switch self {
        case .notTested: return ProTheme.textSecondary
        case .passed: return ProTheme.success
        case .warning: return ProTheme.warning
        case .failed: return ProTheme.danger
        }
    }

    var titleAR: String {
        switch self {
        case .notTested: return "لم يُختبر"
        case .passed: return "ناجح"
        case .warning: return "تنبيه"
        case .failed: return "فشل"
        }
    }

    var titleEN: String {
        switch self {
        case .notTested: return "Untested"
        case .passed: return "Passed"
        case .warning: return "Warning"
        case .failed: return "Failed"
        }
    }
}

enum InspectionTestID: String, CaseIterable, Identifiable {
    // Tab 1: Identity & NTRA
    case hardwareMatch
    case aboutOCR
    case imeiLuhn

    // Tab 2: Battery, Panic & NAND
    case batteryStress
    case standbyDrain
    case analyticsCapacity
    case panicLogs
    case nandSpeed
    case chargingStability

    // Tab 3: Display & Touch
    case refreshRate
    case lockScreenHaptic
    case oledColors
    case touchGrid
    case ghostTouch
    case proximitySensor

    // Tab 4: Hardware, Audio, Camera & Antenna (Phase 2)
    case fakeCall
    case earpieceEndurance
    case speakerStereoSweep
    case microphones
    case cameraLenses
    case flashAndLidar
    case wifiAntenna
    case bluetoothRSSI
    case gpsAntenna
    case wirelessNFC
    case barometerSeal
    case buttonsAndSensors
    case biometrics
    case icloudMDM

    var id: String { rawValue }

    var defaultDeductionAmount: Double {
        switch self {
        case .hardwareMatch, .aboutOCR: return 0
        case .imeiLuhn: return 1500
        case .batteryStress, .analyticsCapacity: return 1200
        case .standbyDrain, .panicLogs: return 3500
        case .nandSpeed: return 1500
        case .chargingStability: return 800
        case .refreshRate, .oledColors: return 4000
        case .lockScreenHaptic, .touchGrid, .ghostTouch: return 2500
        case .proximitySensor: return 600
        case .fakeCall, .earpieceEndurance, .speakerStereoSweep, .microphones: return 900
        case .cameraLenses: return 2800
        case .flashAndLidar: return 1000
        case .wifiAntenna, .bluetoothRSSI, .gpsAntenna: return 1500
        case .wirelessNFC, .barometerSeal: return 700
        case .buttonsAndSensors: return 600
        case .biometrics: return 3500
        case .icloudMDM: return 5000
        }
    }

    func title(isArabic: Bool) -> String {
        switch self {
        case .hardwareMatch: return isArabic ? "مطابقة الهاردوير الأصلي" : "Hardware Spec Match"
        case .aboutOCR: return isArabic ? "قراءة صفحة حول (OCR)" : "About Screen OCR"
        case .imeiLuhn: return isArabic ? "فحص IMEI (Luhn)" : "IMEI Luhn Check"
        case .batteryStress: return isArabic ? "إجهاد البطارية والحرارة" : "Battery Stress & Thermal"
        case .standbyDrain: return isArabic ? "تسريب السكون (Standby)" : "Standby Board Drain"
        case .analyticsCapacity: return isArabic ? "تحليل السعة والدورات" : "Analytics Capacity & Cycles"
        case .panicLogs: return isArabic ? "تحليل أعطال panic-full" : "Panic-Full Log Analysis"
        case .nandSpeed: return isArabic ? "سرعة ذاكرة NAND" : "NAND Storage Speed"
        case .chargingStability: return isArabic ? "استقرار سوكيت الشحن" : "Charging Socket Stability"
        case .refreshRate: return isArabic ? "تردد الشاشة الفعلي (Hz)" : "Display Refresh Rate (Hz)"
        case .lockScreenHaptic: return isArabic ? "الضغط المطول وزوايا القفل" : "Lock Screen Haptic Touch"
        case .oledColors: return isArabic ? "الألوان والـ OLED والتطبيع" : "OLED, Colors & Burn-in"
        case .touchGrid: return isArabic ? "شبكة اللمس الكاملة" : "Full Touch Grid"
        case .ghostTouch: return isArabic ? "اختبار اللمس الوهمي" : "Ghost Touch Test"
        case .proximitySensor: return isArabic ? "حساس المكالمات (Proximity)" : "Proximity Sensor"
        case .fakeCall: return isArabic ? "اختبار المكالمة الوهمية" : "Fake Call Test"
        case .earpieceEndurance: return isArabic ? "تحمّل السماعة العلوية" : "Earpiece Endurance"
        case .speakerStereoSweep: return isArabic ? "السماعة السفلية والستيريو" : "Stereo & Freq Sweep"
        case .microphones: return isArabic ? "اختبار المايكروفونات" : "Microphones Array"
        case .cameraLenses: return isArabic ? "العدسات و OIS والغبار" : "Camera Lenses & OIS"
        case .flashAndLidar: return isArabic ? "الفلاش و LiDAR" : "Flash & LiDAR"
        case .wifiAntenna: return isArabic ? "أنتنة الوايفاي (قريب/بعيد)" : "Wi-Fi Antenna (Near/Far)"
        case .bluetoothRSSI: return isArabic ? "البلوتوث (BLE RSSI)" : "Bluetooth BLE RSSI"
        case .gpsAntenna: return isArabic ? "اختبار GPS والموقع" : "GPS Antenna Lock"
        case .wirelessNFC: return isArabic ? "الشحن اللاسلكي و NFC" : "Wireless & CoreNFC"
        case .barometerSeal: return isArabic ? "البارومتر وعزل الضغط" : "Barometer Seal Check"
        case .buttonsAndSensors: return isArabic ? "الأزرار والدوران والـ Taptic" : "Buttons, Rotation & Taptic"
        case .biometrics: return isArabic ? "Face ID / Touch ID" : "Face ID / Touch ID"
        case .icloudMDM: return isArabic ? "فحص iCloud Bypass & MDM" : "iCloud Bypass & MDM"
        }
    }
}

struct InspectionTestRecord {
    var status: TestStatus = .notTested
    var summaryAR: String = "لم يتم الفحص بعد"
    var summaryEN: String = "Not tested yet"
    var updatedAt: Date? = nil
}

struct ShopArchiveRecord: Identifiable, Codable {
    let id: UUID
    let date: Date
    let modelName: String
    let imei: String
    let serial: String
    let scorePercentage: Int
    let passedCount: Int
    let warningCount: Int
    let failedCount: Int
    let notes: String
}

struct TestExplanationPayload: Identifiable {
    let id = UUID()
    let testID: InspectionTestID
    let status: TestStatus
    let readingText: String
    let whyAR: String
    let whyEN: String
    let meaningAR: String
    let meaningEN: String
}

@MainActor
final class InspectionStore: ObservableObject {
    private static let shopNameKey = "iInspectPro.shopName"
    private static let shopPhoneKey = "iInspectPro.shopPhone"
    private static let archiveKey = "iInspectPro.shopArchive"

    @Published var records: [InspectionTestID: InspectionTestRecord] = {
        var dict: [InspectionTestID: InspectionTestRecord] = [:]
        for id in InspectionTestID.allCases {
            dict[id] = InspectionTestRecord()
        }
        return dict
    }()

    // Device & OCR extracted details
    @Published var hardwareIdentifier: String = ""
    @Published var detectedSpec: iPhoneHardwareSpec?
    @Published var extractedModelNumber: String = ""
    @Published var extractedSerialNumber: String = ""
    @Published var extractedIMEI1: String = ""
    @Published var extractedIMEI2: String = ""
    @Published var extractedCarrierLock: String = ""

    // Battery & Analytics metrics
    @Published var cycleCount: Int?
    @Published var nominalCapacityMah: Int?
    @Published var panicSummaryAR: String = ""
    @Published var panicSummaryEN: String = ""
    @Published var nandWriteMBps: Double?
    @Published var nandReadMBps: Double?

    // Display & Touch metrics
    @Published var measuredRefreshRateHz: Int?

    // Shop details, Signature & Archive
    @Published var shopName: String {
        didSet { UserDefaults.standard.set(shopName, forKey: Self.shopNameKey) }
    }
    @Published var shopPhone: String {
        didSet { UserDefaults.standard.set(shopPhone, forKey: Self.shopPhoneKey) }
    }
    @Published var inspectorNotes: String = ""
    @Published var customerSignatureImage: UIImage?
    @Published var archiveRecords: [ShopArchiveRecord] = []

    // Global Active Test Lock & Explanation Sheet
    @Published var activeTestTitle: String? = nil
    private var activeTestStopHandler: (() -> Void)?
    @Published var activeExplanation: TestExplanationPayload? = nil

    var isAnyTestRunning: Bool { activeTestTitle != nil }

    func startActiveTest(title: String, onStop: @escaping () -> Void) {
        activeTestTitle = title
        activeTestStopHandler = onStop
    }

    func stopCurrentActiveTest() {
        activeTestStopHandler?()
        activeTestTitle = nil
        activeTestStopHandler = nil
    }

    func clearActiveTest() {
        activeTestTitle = nil
        activeTestStopHandler = nil
    }

    func presentExplanation(
        testID: InspectionTestID,
        status: TestStatus,
        readingText: String,
        whyAR: String,
        whyEN: String,
        meaningAR: String,
        meaningEN: String
    ) {
        activeExplanation = TestExplanationPayload(
            testID: testID,
            status: status,
            readingText: readingText,
            whyAR: whyAR,
            whyEN: whyEN,
            meaningAR: meaningAR,
            meaningEN: meaningEN
        )
    }

    init() {
        self.shopName = UserDefaults.standard.string(forKey: Self.shopNameKey) ?? ""
        self.shopPhone = UserDefaults.standard.string(forKey: Self.shopPhoneKey) ?? ""
        loadArchive()

        let current = DeviceSpecsDatabase.currentDeviceSpec()
        self.hardwareIdentifier = current.identifier
        self.detectedSpec = current.spec
        if let spec = current.spec {
            records[.hardwareMatch] = InspectionTestRecord(
                status: .passed,
                summaryAR: "\(spec.marketingName) (\(spec.refreshRateHz)Hz / \(spec.displayType.rawValue))",
                summaryEN: "\(spec.marketingName) (\(spec.refreshRateHz)Hz / \(spec.displayType.rawValue))",
                updatedAt: Date()
            )
        }
    }

    func updateResult(_ id: InspectionTestID, status: TestStatus, summaryAR: String, summaryEN: String) {
        records[id] = InspectionTestRecord(
            status: status,
            summaryAR: summaryAR,
            summaryEN: summaryEN,
            updatedAt: Date()
        )
    }

    func record(for id: InspectionTestID) -> InspectionTestRecord {
        records[id] ?? InspectionTestRecord()
    }

    var totalCount: Int { InspectionTestID.allCases.count }

    var completedCount: Int {
        records.values.filter { $0.status != .notTested }.count
    }

    var passedCount: Int {
        records.values.filter { $0.status == .passed }.count
    }

    var warningCount: Int {
        records.values.filter { $0.status == .warning }.count
    }

    var failedCount: Int {
        records.values.filter { $0.status == .failed }.count
    }

    var progress: Double {
        guard totalCount > 0 else { return 0 }
        return Double(completedCount) / Double(totalCount)
    }

    var scorePercentage: Int {
        guard completedCount > 0 else { return 0 }
        var points = 0.0
        for rec in records.values where rec.status != .notTested {
            switch rec.status {
            case .passed: points += 1.0
            case .warning: points += 0.5
            case .failed, .notTested: points += 0.0
            }
        }
        return Int((points / Double(completedCount)) * 100.0)
    }

    // MARK: - Shop Archive
    func saveCurrentToArchive() {
        let entry = ShopArchiveRecord(
            id: UUID(),
            date: Date(),
            modelName: detectedSpec?.marketingName ?? hardwareIdentifier,
            imei: extractedIMEI1.isEmpty ? "N/A" : extractedIMEI1,
            serial: extractedSerialNumber.isEmpty ? "N/A" : extractedSerialNumber,
            scorePercentage: scorePercentage,
            passedCount: passedCount,
            warningCount: warningCount,
            failedCount: failedCount,
            notes: inspectorNotes
        )
        archiveRecords.insert(entry, at: 0)
        persistArchive()
    }

    func deleteArchiveRecord(id: UUID) {
        archiveRecords.removeAll { $0.id == id }
        persistArchive()
    }

    private func loadArchive() {
        guard let data = UserDefaults.standard.data(forKey: Self.archiveKey),
              let decoded = try? JSONDecoder().decode([ShopArchiveRecord].self, from: data) else {
            archiveRecords = []
            return
        }
        archiveRecords = decoded
    }

    private func persistArchive() {
        if let data = try? JSONEncoder().encode(archiveRecords) {
            UserDefaults.standard.set(data, forKey: Self.archiveKey)
        }
    }

    // MARK: - Fair Price Calculator
    var failedTestIDs: [InspectionTestID] {
        InspectionTestID.allCases.filter { record(for: $0).status == .failed }
    }

    func fairBuyPrice(baseCleanPrice: Double) -> Double {
        let totalDeduction = failedTestIDs.reduce(0.0) { $0 + $1.defaultDeductionAmount }
        return max(0, baseCleanPrice - totalDeduction)
    }

    func resetAllTests() {
        for id in InspectionTestID.allCases {
            records[id] = InspectionTestRecord()
        }
        if let spec = detectedSpec {
            records[.hardwareMatch] = InspectionTestRecord(
                status: .passed,
                summaryAR: "\(spec.marketingName) (\(spec.refreshRateHz)Hz / \(spec.displayType.rawValue))",
                summaryEN: "\(spec.marketingName) (\(spec.refreshRateHz)Hz / \(spec.displayType.rawValue))",
                updatedAt: Date()
            )
        }
        extractedModelNumber = ""
        extractedSerialNumber = ""
        extractedIMEI1 = ""
        extractedIMEI2 = ""
        extractedCarrierLock = ""
        cycleCount = nil
        nominalCapacityMah = nil
        panicSummaryAR = ""
        panicSummaryEN = ""
        nandWriteMBps = nil
        nandReadMBps = nil
        measuredRefreshRateHz = nil
        customerSignatureImage = nil
    }
}
