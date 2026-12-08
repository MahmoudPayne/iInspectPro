import SwiftUI
import PhotosUI

struct IdentityTabView: View {
    @EnvironmentObject var store: InspectionStore
    @EnvironmentObject var l10n: LocalizationManager
    @EnvironmentObject var soundHaptics: SoundHapticsManager

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var isScanningOCR = false
    @State private var showCameraScanner = false
    @State private var safariItem: IdentifiableURL?
    @State private var copiedBanner: String?

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                hardwareComparisonCard
                aboutOCRCard
                imeiAndPortalsCard
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(ProTheme.background)
        .onChange(of: selectedPhotoItem) { newItem in
            guard let newItem else { return }
            Task {
                await processPhotoItem(newItem)
            }
        }
        .sheet(isPresented: $showCameraScanner) {
            CameraImagePicker { image in
                Task { await runOCR(on: image) }
            }
        }
        .sheet(item: $safariItem) { item in
            SafariWebView(url: item.url)
                .ignoresSafeArea()
        }
    }

    // MARK: - 1. Hardware Auto-Comparison Card
    private var hardwareComparisonCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(
                    l10n.t("مطابقة الهاردوير الأصلي", "Hardware Spec Match"),
                    systemImage: "cpu.fill"
                )
                .font(.headline)
                .foregroundColor(ProTheme.textPrimary)
                .arabicSafeText()

                Spacer()
                ProStatusBadge(status: store.record(for: .hardwareMatch).status, isArabic: l10n.isArabic)
            }

            if let spec = store.detectedSpec {
                VStack(spacing: 8) {
                    specRow(l10n.t("الموديل الحقيقي", "Device Model"), spec.marketingName)
                    specRow(l10n.t("المعرّف", "Identifier"), store.hardwareIdentifier)
                    specRow(l10n.t("تردد الشاشة الأصلي", "Native Refresh Rate"), "\(spec.refreshRateHz) Hz")
                    specRow(l10n.t("نوع الشاشة", "Panel Type"), spec.displayType.rawValue)
                    specRow(l10n.t("عدد العدسات الخلفية", "Rear Cameras"), "\(spec.rearCamerasCount)")
                    specRow("LiDAR", spec.hasLiDAR ? l10n.t("مدعوم", "Supported") : l10n.t("غير متوفر", "None"))
                    specRow(l10n.t("سعة البطارية التصميمية", "Design Battery"), "\(spec.designBatteryMah) mAh")
                }
            } else {
                Text(
                    l10n.t(
                        "المعرف الحالي (\(store.hardwareIdentifier)) غير موجود في قاعدة البيانات (مثل المحاكي).",
                        "Current identifier (\(store.hardwareIdentifier)) is not in the iPhone database (e.g. Simulator)."
                    )
                )
                .font(.subheadline)
                .foregroundColor(ProTheme.warning)
                .arabicSafeText()
            }
        }
        .proCard()
    }

    // MARK: - 2. About Screen OCR Card
    private var aboutOCRCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(
                    l10n.t("مسح صفحة (حول) بالذكاء الاصطناعي", "Settings > About OCR"),
                    systemImage: "doc.text.viewfinder"
                )
                .font(.headline)
                .foregroundColor(ProTheme.textPrimary)
                .arabicSafeText()

                Spacer()
                ProStatusBadge(status: store.record(for: .aboutOCR).status, isArabic: l10n.isArabic)
            }

            Text(
                l10n.t(
                    "استورد سكرين شوت لصفحة (الإعدادات ← عام ← حول) أو امسحها بالكاميرا لاستخراج رقم الموديل والسيريال والـ IMEI.",
                    "Import a screenshot of (Settings > General > About) or scan via camera to extract Model Number, Serial, and IMEI."
                )
            )
            .font(.caption)
            .foregroundColor(ProTheme.textSecondary)
            .arabicSafeText()

            HStack(spacing: 10) {
                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    Label(l10n.t("استيراد صورة", "Import Photo"), systemImage: "photo.on.rectangle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(ProPrimaryButtonStyle(color: ProTheme.accent))

                Button {
                    soundHaptics.playTap()
                    showCameraScanner = true
                } label: {
                    Label(l10n.t("مسح بالكاميرا", "Camera Scan"), systemImage: "camera.viewfinder")
                }
                .buttonStyle(ProSecondaryButtonStyle(color: ProTheme.accent))
            }

            if isScanningOCR {
                HStack(spacing: 8) {
                    ProgressView().tint(ProTheme.accent)
                    Text(l10n.t("جاري قراءة البيانات...", "Extracting text via Vision OCR..."))
                        .font(.caption)
                        .foregroundColor(ProTheme.textSecondary)
                }
            }

            VStack(spacing: 8) {
                editableField(l10n.t("رقم الموديل (Model Number)", "Model Number"), text: $store.extractedModelNumber)
                editableField(l10n.t("الرقم التسلسلي (Serial)", "Serial Number"), text: $store.extractedSerialNumber)
                editableField("IMEI 1", text: $store.extractedIMEI1)
                editableField("IMEI 2", text: $store.extractedIMEI2)
                editableField(l10n.t("حالة القفل (Carrier Lock)", "Carrier Lock"), text: $store.extractedCarrierLock)
            }

            if let decoded = DeviceSpecsDatabase.decodeModelNumber(store.extractedModelNumber) {
                VStack(alignment: .leading, spacing: 6) {
                    Divider().background(ProTheme.border)
                    Text(l10n.t("تحليل كود الموديل (\(decoded.raw))", "Model Code Analysis (\(decoded.raw))"))
                        .font(.caption.weight(.bold))
                        .foregroundColor(ProTheme.accent)

                    specRow(
                        l10n.t("الحالة (\(decoded.originCode))", "Origin (\(decoded.originCode))"),
                        l10n.isArabic ? decoded.originMeaningAR : decoded.originMeaningEN
                    )
                    specRow(
                        l10n.t("الدولة (\(decoded.regionCode))", "Region (\(decoded.regionCode))"),
                        l10n.isArabic ? decoded.regionMeaningAR : decoded.regionMeaningEN
                    )
                }
                .padding(.top, 4)
            }
        }
        .proCard()
    }

    // MARK: - 3. IMEI Luhn & NTRA / Apple Portals
    private var imeiAndPortalsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(
                    l10n.t("فحص IMEI والضريبة والضمان", "IMEI, NTRA Tax & Coverage"),
                    systemImage: "checkmark.shield.fill"
                )
                .font(.headline)
                .foregroundColor(ProTheme.textPrimary)
                .arabicSafeText()

                Spacer()
                ProStatusBadge(status: store.record(for: .imeiLuhn).status, isArabic: l10n.isArabic)
            }

            Button {
                validateIMEIs()
            } label: {
                Label(l10n.t("تحقق من صحة IMEI (Luhn) ونسخ", "Verify IMEI (Luhn) & Copy"), systemImage: "barcode.viewfinder")
            }
            .buttonStyle(ProPrimaryButtonStyle(color: ProTheme.success))

            if let copiedBanner {
                Text(copiedBanner)
                    .font(.caption.weight(.medium))
                    .foregroundColor(ProTheme.success)
                    .arabicSafeText()
            }

            HStack(spacing: 10) {
                Button {
                    copyPrimaryIMEIAndOpen(urlString: "https://telephony.tra.gov.eg")
                } label: {
                    Label(l10n.t("تليفوني (ضريبة مصر)", "NTRA Egypt Tax"), systemImage: "safari.fill")
                }
                .buttonStyle(ProSecondaryButtonStyle(color: ProTheme.warning))

                Button {
                    copyPrimaryIMEIAndOpen(urlString: "https://checkcoverage.apple.com")
                } label: {
                    Label(l10n.t("ضمان آبل", "Apple Coverage"), systemImage: "apple.logo")
                }
                .buttonStyle(ProSecondaryButtonStyle(color: ProTheme.accent))
            }
        }
        .proCard()
    }

    // MARK: - Helpers
    private func specRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(.subheadline)
                .foregroundColor(ProTheme.textSecondary)
                .arabicSafeText()
            Spacer(minLength: 8)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(ProTheme.textPrimary)
                .multilineTextAlignment(.trailing)
                .arabicSafeText()
        }
        .padding(.vertical, 2)
    }

    private func editableField(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundColor(ProTheme.textSecondary)
                .arabicSafeText()
            TextField(title, text: text)
                .font(.subheadline.monospaced())
                .foregroundColor(ProTheme.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(ProTheme.elevated)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }

    private func processPhotoItem(_ item: PhotosPickerItem) async {
        isScanningOCR = true
        defer { isScanningOCR = false }
        if let data = try? await item.loadTransferable(type: Data.self),
           let image = UIImage(data: data) {
            await runOCR(on: image)
        }
    }

    private func runOCR(on image: UIImage) async {
        isScanningOCR = true
        let result = await AboutOCRScanner.recognize(image: image)
        isScanningOCR = false

        if !result.modelNumber.isEmpty { store.extractedModelNumber = result.modelNumber }
        if !result.serialNumber.isEmpty { store.extractedSerialNumber = result.serialNumber }
        if !result.imei1.isEmpty { store.extractedIMEI1 = result.imei1 }
        if !result.imei2.isEmpty { store.extractedIMEI2 = result.imei2 }
        if !result.carrierLock.isEmpty { store.extractedCarrierLock = result.carrierLock }

        if !result.modelNumber.isEmpty || !result.imei1.isEmpty || !result.serialNumber.isEmpty {
            soundHaptics.playSuccess()
            store.updateResult(
                .aboutOCR,
                status: .passed,
                summaryAR: "تم استخراج البيانات (\(result.modelNumber))",
                summaryEN: "Extracted (\(result.modelNumber))"
            )
            validateIMEIs(silentIfEmpty: true)
        } else {
            soundHaptics.playWarning()
            store.updateResult(
                .aboutOCR,
                status: .warning,
                summaryAR: "لم يتم العثور على بيانات واضحة، يرجى الإدخال يدوياً",
                summaryEN: "No clear fields found, please enter manually"
            )
        }
    }

    private func validateIMEIs(silentIfEmpty: Bool = false) {
        let imei1 = store.extractedIMEI1.filter(\.isNumber)
        let imei2 = store.extractedIMEI2.filter(\.isNumber)

        if imei1.isEmpty && imei2.isEmpty {
            if !silentIfEmpty {
                soundHaptics.playFail()
                store.updateResult(
                    .imeiLuhn,
                    status: .failed,
                    summaryAR: "لا يوجد IMEI للفحص",
                    summaryEN: "No IMEI entered"
                )
            }
            return
        }

        let valid1 = imei1.isEmpty ? true : DeviceSpecsDatabase.isValidIMEI(imei1)
        let valid2 = imei2.isEmpty ? true : DeviceSpecsDatabase.isValidIMEI(imei2)

        if !imei1.isEmpty {
            UIPasteboard.general.string = imei1
            copiedBanner = l10n.t("تم نسخ IMEI: \(imei1)", "Copied IMEI: \(imei1)")
        }

        if valid1 && valid2 {
            soundHaptics.playSuccess()
            store.updateResult(
                .imeiLuhn,
                status: .passed,
                summaryAR: "IMEI سليم وصحيح (Luhn Pass)",
                summaryEN: "IMEI Valid (Luhn Pass)"
            )
        } else {
            soundHaptics.playFail()
            store.updateResult(
                .imeiLuhn,
                status: .failed,
                summaryAR: "IMEI غير صالح أو ناقص (Luhn Fail)",
                summaryEN: "Invalid IMEI (Luhn Fail)"
            )
        }
    }

    private func copyPrimaryIMEIAndOpen(urlString: String) {
        soundHaptics.playTap()
        let imei1 = store.extractedIMEI1.filter(\.isNumber)
        if !imei1.isEmpty {
            UIPasteboard.general.string = imei1
            copiedBanner = l10n.t("تم نسخ IMEI تلقائياً: \(imei1)", "Auto-copied IMEI: \(imei1)")
        } else if !store.extractedSerialNumber.isEmpty {
            UIPasteboard.general.string = store.extractedSerialNumber
            copiedBanner = l10n.t("تم نسخ السيريال تلقائياً", "Auto-copied Serial")
        }
        if let url = URL(string: urlString) {
            safariItem = IdentifiableURL(url: url)
        }
    }
}

struct IdentifiableURL: Identifiable {
    let id = UUID()
    let url: URL
}
