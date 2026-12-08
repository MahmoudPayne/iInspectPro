import Foundation
import UIKit

enum DisplayPanelType: String {
    case oled = "OLED"
    case lcd = "LCD"
}

struct iPhoneHardwareSpec: Identifiable {
    let id: String
    let marketingName: String
    let refreshRateHz: Int
    let displayType: DisplayPanelType
    let rearCamerasCount: Int
    let hasLiDAR: Bool
    let designBatteryMah: Int

    var isProMotion: Bool { refreshRateHz >= 120 }
}

struct ModelNumberDecoded {
    let raw: String
    let originCode: String
    let originMeaningAR: String
    let originMeaningEN: String
    let regionCode: String
    let regionMeaningAR: String
    let regionMeaningEN: String
}

enum DeviceSpecsDatabase {
    static let specsByIdentifier: [String: iPhoneHardwareSpec] = {
        let list: [iPhoneHardwareSpec] = [
            // iPhone 11 Series
            iPhoneHardwareSpec(id: "iPhone12,1", marketingName: "iPhone 11", refreshRateHz: 60, displayType: .lcd, rearCamerasCount: 2, hasLiDAR: false, designBatteryMah: 3110),
            iPhoneHardwareSpec(id: "iPhone12,3", marketingName: "iPhone 11 Pro", refreshRateHz: 60, displayType: .oled, rearCamerasCount: 3, hasLiDAR: false, designBatteryMah: 3046),
            iPhoneHardwareSpec(id: "iPhone12,5", marketingName: "iPhone 11 Pro Max", refreshRateHz: 60, displayType: .oled, rearCamerasCount: 3, hasLiDAR: false, designBatteryMah: 3969),
            iPhoneHardwareSpec(id: "iPhone12,8", marketingName: "iPhone SE (2nd gen)", refreshRateHz: 60, displayType: .lcd, rearCamerasCount: 1, hasLiDAR: false, designBatteryMah: 1821),

            // iPhone 12 Series
            iPhoneHardwareSpec(id: "iPhone13,1", marketingName: "iPhone 12 mini", refreshRateHz: 60, displayType: .oled, rearCamerasCount: 2, hasLiDAR: false, designBatteryMah: 2227),
            iPhoneHardwareSpec(id: "iPhone13,2", marketingName: "iPhone 12", refreshRateHz: 60, displayType: .oled, rearCamerasCount: 2, hasLiDAR: false, designBatteryMah: 2815),
            iPhoneHardwareSpec(id: "iPhone13,3", marketingName: "iPhone 12 Pro", refreshRateHz: 60, displayType: .oled, rearCamerasCount: 3, hasLiDAR: true, designBatteryMah: 2815),
            iPhoneHardwareSpec(id: "iPhone13,4", marketingName: "iPhone 12 Pro Max", refreshRateHz: 60, displayType: .oled, rearCamerasCount: 3, hasLiDAR: true, designBatteryMah: 3687),

            // iPhone 13 Series & SE 3
            iPhoneHardwareSpec(id: "iPhone14,4", marketingName: "iPhone 13 mini", refreshRateHz: 60, displayType: .oled, rearCamerasCount: 2, hasLiDAR: false, designBatteryMah: 2406),
            iPhoneHardwareSpec(id: "iPhone14,5", marketingName: "iPhone 13", refreshRateHz: 60, displayType: .oled, rearCamerasCount: 2, hasLiDAR: false, designBatteryMah: 3227),
            iPhoneHardwareSpec(id: "iPhone14,2", marketingName: "iPhone 13 Pro", refreshRateHz: 120, displayType: .oled, rearCamerasCount: 3, hasLiDAR: true, designBatteryMah: 3095),
            iPhoneHardwareSpec(id: "iPhone14,3", marketingName: "iPhone 13 Pro Max", refreshRateHz: 120, displayType: .oled, rearCamerasCount: 3, hasLiDAR: true, designBatteryMah: 4352),
            iPhoneHardwareSpec(id: "iPhone14,6", marketingName: "iPhone SE (3rd gen)", refreshRateHz: 60, displayType: .lcd, rearCamerasCount: 1, hasLiDAR: false, designBatteryMah: 2018),

            // iPhone 14 Series
            iPhoneHardwareSpec(id: "iPhone14,7", marketingName: "iPhone 14", refreshRateHz: 60, displayType: .oled, rearCamerasCount: 2, hasLiDAR: false, designBatteryMah: 3279),
            iPhoneHardwareSpec(id: "iPhone14,8", marketingName: "iPhone 14 Plus", refreshRateHz: 60, displayType: .oled, rearCamerasCount: 2, hasLiDAR: false, designBatteryMah: 4325),
            iPhoneHardwareSpec(id: "iPhone15,2", marketingName: "iPhone 14 Pro", refreshRateHz: 120, displayType: .oled, rearCamerasCount: 3, hasLiDAR: true, designBatteryMah: 3200),
            iPhoneHardwareSpec(id: "iPhone15,3", marketingName: "iPhone 14 Pro Max", refreshRateHz: 120, displayType: .oled, rearCamerasCount: 3, hasLiDAR: true, designBatteryMah: 4323),

            // iPhone 15 Series
            iPhoneHardwareSpec(id: "iPhone15,4", marketingName: "iPhone 15", refreshRateHz: 60, displayType: .oled, rearCamerasCount: 2, hasLiDAR: false, designBatteryMah: 3349),
            iPhoneHardwareSpec(id: "iPhone15,5", marketingName: "iPhone 15 Plus", refreshRateHz: 60, displayType: .oled, rearCamerasCount: 2, hasLiDAR: false, designBatteryMah: 4383),
            iPhoneHardwareSpec(id: "iPhone16,1", marketingName: "iPhone 15 Pro", refreshRateHz: 120, displayType: .oled, rearCamerasCount: 3, hasLiDAR: true, designBatteryMah: 3274),
            iPhoneHardwareSpec(id: "iPhone16,2", marketingName: "iPhone 15 Pro Max", refreshRateHz: 120, displayType: .oled, rearCamerasCount: 3, hasLiDAR: true, designBatteryMah: 4422),

            // iPhone 16 Series
            iPhoneHardwareSpec(id: "iPhone17,3", marketingName: "iPhone 16", refreshRateHz: 60, displayType: .oled, rearCamerasCount: 2, hasLiDAR: false, designBatteryMah: 3561),
            iPhoneHardwareSpec(id: "iPhone17,4", marketingName: "iPhone 16 Plus", refreshRateHz: 60, displayType: .oled, rearCamerasCount: 2, hasLiDAR: false, designBatteryMah: 4674),
            iPhoneHardwareSpec(id: "iPhone17,1", marketingName: "iPhone 16 Pro", refreshRateHz: 120, displayType: .oled, rearCamerasCount: 3, hasLiDAR: true, designBatteryMah: 3582),
            iPhoneHardwareSpec(id: "iPhone17,2", marketingName: "iPhone 16 Pro Max", refreshRateHz: 120, displayType: .oled, rearCamerasCount: 3, hasLiDAR: true, designBatteryMah: 4685)
        ]
        return Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
    }()

    static func currentHardwareIdentifier() -> String {
        var systemInfo = utsname()
        uname(&systemInfo)
        let machineMirror = Mirror(reflecting: systemInfo.machine)
        let identifier = machineMirror.children.reduce("") { identifier, element in
            guard let value = element.value as? Int8, value != 0 else { return identifier }
            return identifier + String(UnicodeScalar(UInt8(value)))
        }
        if identifier == "x86_64" || identifier == "arm64" {
            if let simID = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"], !simID.isEmpty {
                return simID
            }
        }
        return identifier
    }

    static func currentDeviceSpec() -> (identifier: String, spec: iPhoneHardwareSpec?) {
        let id = currentHardwareIdentifier()
        return (id, specsByIdentifier[id])
    }

    static func decodeModelNumber(_ modelNumber: String) -> ModelNumberDecoded? {
        let cleaned = modelNumber.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard cleaned.count >= 4 else { return nil }

        let firstChar = String(cleaned.prefix(1))
        let originInfo: (String, String) = {
            switch firstChar {
            case "M":
                return ("جهاز جديد أصلي (Retail)", "Brand New Retail Unit")
            case "F":
                return ("مجدد رسمي من آبل (Refurbished)", "Apple Official Refurbished")
            case "N":
                return ("جهاز استبدال ضمان (Replacement)", "Apple Warranty Replacement")
            case "3":
                return ("جهاز عرض متجر (Demo Unit)", "Store Demo / Display Unit")
            default:
                return ("كود غير قياسي (\(firstChar))", "Non-standard Prefix (\(firstChar))")
            }
        }()

        // Extract region code before slash (e.g. MQ9T3LL/A -> LL)
        let basePart = cleaned.components(separatedBy: "/").first ?? cleaned
        var regionCode = ""
        if basePart.count >= 2 {
            let suffix2 = String(basePart.suffix(2))
            if suffix2.allSatisfy({ $0.isLetter }) {
                regionCode = suffix2
            } else if let last = basePart.last, last.isLetter {
                regionCode = String(last)
            }
        }

        let regionInfo: (String, String) = {
            switch regionCode {
            case "LL": return ("أمريكا (USA)", "United States (USA)")
            case "J":  return ("اليابان (صوت كاميرا دائم)", "Japan (Permanent Shutter Sound)")
            case "CH": return ("الصين (شريحتين فعليتين)", "China Mainland (Dual Physical SIM)")
            case "ZA": return ("سنغافورة / هونج كونج", "Singapore / Hong Kong")
            case "AE": return ("الإمارات / الشرق الأوسط", "UAE / Middle East")
            case "ZD": return ("أوروبا (ألمانيا / النمسا)", "Europe (Germany / Austria)")
            case "EG": return ("مصر (ضمان محلي)", "Egypt (Local Region)")
            case "B":  return ("بريطانيا / أيرلندا", "UK / Ireland")
            case "C":  return ("كندا", "Canada")
            case "X":  return ("أستراليا / نيوزيلندا", "Australia / New Zealand")
            case "ZP": return ("هونج كونج / ماكاو", "Hong Kong / Macau")
            case "KH": return ("كوريا الجنوبية", "South Korea")
            case "HN": return ("الهند", "India")
            case "":   return ("غير محدد", "Unspecified")
            default:   return ("منطقة (\(regionCode))", "Region (\(regionCode))")
            }
        }()

        return ModelNumberDecoded(
            raw: cleaned,
            originCode: firstChar,
            originMeaningAR: originInfo.0,
            originMeaningEN: originInfo.1,
            regionCode: regionCode.isEmpty ? "-" : regionCode,
            regionMeaningAR: regionInfo.0,
            regionMeaningEN: regionInfo.1
        )
    }

    static func isValidIMEI(_ imei: String) -> Bool {
        let digits = imei.filter(\.isNumber)
        guard digits.count == 15 else { return false }
        var sum = 0
        for (index, char) in digits.enumerated() {
            guard let digit = Int(String(char)) else { return false }
            if index % 2 == 1 {
                let doubled = digit * 2
                sum += doubled > 9 ? (doubled - 9) : doubled
            } else {
                sum += digit
            }
        }
        return sum % 10 == 0
    }
}
