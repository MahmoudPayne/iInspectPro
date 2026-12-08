import SwiftUI

struct ReportTabView: View {
    @EnvironmentObject var store: InspectionStore
    @EnvironmentObject var l10n: LocalizationManager
    @EnvironmentObject var soundHaptics: SoundHapticsManager

    @State private var signatureStrokes: [[CGPoint]] = []
    @State private var generatedPDFURL: URL?
    @State private var baseCleanPriceText: String = ""
    @State private var archiveSearchIMEI: String = ""
    @State private var archiveSavedBanner = false

    private var filteredArchive: [ShopArchiveRecord] {
        let q = archiveSearchIMEI.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return store.archiveRecords }
        return store.archiveRecords.filter {
            $0.imei.localizedCaseInsensitiveContains(q) ||
            $0.modelName.localizedCaseInsensitiveContains(q) ||
            $0.serial.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                scoreSummaryCard
                fairPriceCalculatorCard
                shopAndSignatureCard
                exportPDFCard
                shopArchiveCard
                testsBreakdownCard
            }
            .proTabScrollContent()
        }
        .background(ProTheme.backgroundGradient.ignoresSafeArea())
    }

    // MARK: - 1. Score Summary Card
    private var scoreSummaryCard: some View {
        VStack(spacing: 12) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(l10n.t("التقييم النهائي للفحص", "Final Inspection Score"))
                        .font(.headline)
                        .foregroundColor(ProTheme.textPrimary)
                        .arabicSafeText()
                    Text("\(store.completedCount) / \(store.totalCount) \(l10n.t("اختبار مكتمل", "Tests Completed"))")
                        .font(.caption)
                        .foregroundColor(ProTheme.textSecondary)
                }
                Spacer()
                NeonScoreRing(score: store.scorePercentage, size: 68)
            }

            HStack(spacing: 10) {
                statPill(l10n.t("ناجح", "Pass"), count: store.passedCount, color: ProTheme.success)
                statPill(l10n.t("تنبيه", "Warn"), count: store.warningCount, color: ProTheme.warning)
                statPill(l10n.t("فشل", "Fail"), count: store.failedCount, color: ProTheme.danger)
            }
        }
        .proCard()
    }

    // MARK: - 2. Merchant Fair Price Calculator (Private - Not in Customer PDF)
    private var fairPriceCalculatorCard: some View {
        let basePrice = Double(baseCleanPriceText.filter { $0.isNumber || $0 == "." }) ?? 0
        let fairPrice = store.fairBuyPrice(baseCleanPrice: basePrice)
        let failed = store.failedTestIDs

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(l10n.t("وضع التاجر: حاسبة السعر العادل", "Merchant: Fair Buy Price"), systemImage: "banknote.fill")
                    .font(.headline)
                    .foregroundColor(ProTheme.neonCyan)
                    .arabicSafeText()
                Spacer()
                Text(l10n.t("خاص بالمحل", "Shop Only"))
                    .font(.caption2.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(ProTheme.neonPurple.opacity(0.2))
                    .foregroundColor(ProTheme.neonPurple)
                    .clipShape(Capsule())
            }

            TextField(l10n.t("سعر الجهاز السليم في السوق (جنيه/دولار)", "Clean Market Price"), text: $baseCleanPriceText)
                .keyboardType(.decimalPad)
                .padding(10)
                .background(ProTheme.elevated)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .foregroundColor(ProTheme.textPrimary)

            if !failed.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text(l10n.t("الخصومات التلقائية للعيوب المرصودة:", "Auto-Deductions for Failed Tests:"))
                        .font(.caption.bold())
                        .foregroundColor(ProTheme.warning)
                    ForEach(failed) { id in
                        HStack {
                            Text(id.title(isArabic: l10n.isArabic))
                                .font(.caption2)
                                .foregroundColor(ProTheme.textSecondary)
                            Spacer()
                            Text("-\(Int(id.defaultDeductionAmount))")
                                .font(.caption2.monospacedDigit().bold())
                                .foregroundColor(ProTheme.danger)
                        }
                    }
                }
            }

            if basePrice > 0 {
                HStack {
                    Text(l10n.t("أقصى سعر شراء عادل:", "Max Fair Buy Price:"))
                        .font(.subheadline.bold())
                        .foregroundColor(ProTheme.textPrimary)
                    Spacer()
                    Text("\(Int(fairPrice))")
                        .font(.title2.monospacedDigit().bold())
                        .foregroundColor(ProTheme.success)
                }
                .padding(.top, 4)
            }
        }
        .proCard(borderColor: ProTheme.neonCyan.opacity(0.45))
    }

    // MARK: - 3. Shop Info & Customer Signature
    private var shopAndSignatureCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(l10n.t("بيانات المحل وتوقيع العميل", "Shop Info & Customer Signature"), systemImage: "signature")
                .font(.headline)
                .foregroundColor(ProTheme.textPrimary)
                .arabicSafeText()

            TextField(l10n.t("اسم المحل / المركز", "Shop / Store Name"), text: $store.shopName)
                .padding(10)
                .background(ProTheme.elevated)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .foregroundColor(ProTheme.textPrimary)

            TextField(l10n.t("رقم تليفون المحل", "Shop Phone Number"), text: $store.shopPhone)
                .keyboardType(.phonePad)
                .padding(10)
                .background(ProTheme.elevated)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .foregroundColor(ProTheme.textPrimary)

            TextField(l10n.t("ملاحظات إضافية (اختياري)", "Additional Notes (Optional)"), text: $store.inspectorNotes)
                .padding(10)
                .background(ProTheme.elevated)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .foregroundColor(ProTheme.textPrimary)

            HStack {
                Text(l10n.t("توقيع العميل بإصبعه:", "Customer Signature:"))
                    .font(.caption)
                    .foregroundColor(ProTheme.textSecondary)
                Spacer()
                Button(l10n.t("مسح التوقيع", "Clear")) {
                    soundHaptics.playTap()
                    signatureStrokes.removeAll()
                    store.customerSignatureImage = nil
                }
                .font(.caption.weight(.semibold))
                .foregroundColor(ProTheme.danger)
            }

            SignatureCanvasView(strokes: $signatureStrokes)
                .frame(height: 130)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(ProTheme.border, lineWidth: 1)
                )
        }
        .proCard()
    }

    // MARK: - 4. Export PDF & Save to Archive
    private var exportPDFCard: some View {
        VStack(spacing: 10) {
            Button {
                soundHaptics.playTap()
                let sigImg = SignatureCanvasView.renderImage(strokes: signatureStrokes, size: CGSize(width: 320, height: 130))
                store.customerSignatureImage = sigImg
                if let url = PDFReportGenerator.generatePDF(store: store, isArabic: l10n.isArabic, signatureImage: sigImg) {
                    generatedPDFURL = url
                    soundHaptics.playSuccess()
                } else {
                    soundHaptics.playFail()
                }
            } label: {
                Label(l10n.t("توليد شهادة الفحص PDF", "Generate PDF Certificate"), systemImage: "doc.richtext.fill")
            }
            .buttonStyle(ProPrimaryButtonStyle(color: ProTheme.accent))

            if let pdfURL = generatedPDFURL {
                ShareLink(item: pdfURL) {
                    Label(l10n.t("مشاركة / طباعة الـ PDF", "Share / Print PDF"), systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(ProSecondaryButtonStyle(color: ProTheme.success))
            }

            HStack(spacing: 10) {
                Button {
                    soundHaptics.playSuccess()
                    store.saveCurrentToArchive()
                    archiveSavedBanner = true
                } label: {
                    Label(l10n.t("حفظ في الأرشيف", "Save to Archive"), systemImage: "archivebox.fill")
                }
                .buttonStyle(ProSecondaryButtonStyle(color: ProTheme.neonCyan))

                Button {
                    soundHaptics.playWarning()
                    store.resetAllTests()
                    signatureStrokes.removeAll()
                    generatedPDFURL = nil
                    archiveSavedBanner = false
                } label: {
                    Label(l10n.t("فحص جديد", "Reset"), systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(ProSecondaryButtonStyle(color: ProTheme.danger))
            }

            if archiveSavedBanner {
                Text(l10n.t("تم حفظ الفحص في أرشيف المحل بنجاح", "Saved to Shop Archive"))
                    .font(.caption.bold())
                    .foregroundColor(ProTheme.success)
            }
        }
        .proCard()
    }

    // MARK: - 5. Shop Inspection Archive (with IMEI Search)
    private var shopArchiveCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(l10n.t("أرشيف فحوصات المحل", "Shop Inspection Archive"), systemImage: "tray.full.fill")
                .font(.headline)
                .foregroundColor(ProTheme.textPrimary)
                .arabicSafeText()

            TextField(l10n.t("بحث سريع بالـ IMEI أو الموديل...", "Search by IMEI or Model..."), text: $archiveSearchIMEI)
                .padding(9)
                .background(ProTheme.elevated)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .foregroundColor(ProTheme.textPrimary)

            if filteredArchive.isEmpty {
                Text(l10n.t("لا توجد فحوصات محفوظة بعد.", "No archived inspections yet."))
                    .font(.caption)
                    .foregroundColor(ProTheme.textSecondary)
            } else {
                ForEach(filteredArchive.prefix(15)) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(item.modelName) — \(item.scorePercentage)%")
                                .font(.subheadline.bold())
                                .foregroundColor(ProTheme.textPrimary)
                            Text("IMEI: \(item.imei) | \(item.date.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption2.monospacedDigit())
                                .foregroundColor(ProTheme.textSecondary)
                        }
                        Spacer()
                        Button {
                            soundHaptics.playTap()
                            store.deleteArchiveRecord(id: item.id)
                        } label: {
                            Image(systemName: "trash")
                                .foregroundColor(ProTheme.danger)
                        }
                    }
                    .padding(8)
                    .background(ProTheme.elevated)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
        }
        .proCard()
    }

    // MARK: - 6. All Tests Breakdown
    private var testsBreakdownCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(l10n.t("ملخص جميع الاختبارات", "All Tests Breakdown"))
                .font(.headline)
                .foregroundColor(ProTheme.textPrimary)
                .arabicSafeText()

            ForEach(InspectionTestID.allCases) { testID in
                let rec = store.record(for: testID)
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(testID.title(isArabic: l10n.isArabic))
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(ProTheme.textPrimary)
                            .arabicSafeText()
                        Text(l10n.isArabic ? rec.summaryAR : rec.summaryEN)
                            .font(.caption)
                            .foregroundColor(ProTheme.textSecondary)
                            .arabicSafeText()
                    }
                    Spacer(minLength: 8)
                    ProStatusBadge(status: rec.status, isArabic: l10n.isArabic)
                }
                .padding(.vertical, 4)
                if testID != InspectionTestID.allCases.last {
                    Divider().background(ProTheme.border)
                }
            }
        }
        .proCard()
    }

    private func statPill(_ title: String, count: Int, color: Color) -> some View {
        HStack {
            Text(title)
                .font(.caption)
                .foregroundColor(ProTheme.textSecondary)
            Spacer()
            Text("\(count)")
                .font(.subheadline.bold().monospacedDigit())
                .foregroundColor(color)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(ProTheme.elevated)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
