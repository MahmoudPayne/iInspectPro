import SwiftUI

struct ReportTabView: View {
    @EnvironmentObject var store: InspectionStore
    @EnvironmentObject var l10n: LocalizationManager
    @EnvironmentObject var soundHaptics: SoundHapticsManager

    @State private var signatureStrokes: [[CGPoint]] = []
    @State private var generatedPDFURL: URL?

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                scoreSummaryCard
                shopAndSignatureCard
                exportPDFCard
                testsBreakdownCard
                phase2PlaceholderCard
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(ProTheme.background)
    }

    // MARK: - 1. Score Summary Card
    private var scoreSummaryCard: some View {
        VStack(spacing: 12) {
            HStack {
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
                Text("\(store.scorePercentage)%")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundColor(scoreColor)
            }

            HStack(spacing: 10) {
                statPill(l10n.t("ناجح", "Pass"), count: store.passedCount, color: ProTheme.success)
                statPill(l10n.t("تنبيه", "Warn"), count: store.warningCount, color: ProTheme.warning)
                statPill(l10n.t("فشل", "Fail"), count: store.failedCount, color: ProTheme.danger)
            }
        }
        .proCard()
    }

    // MARK: - 2. Shop Info & Customer Signature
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

    // MARK: - 3. Export PDF Card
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

            Button {
                soundHaptics.playWarning()
                store.resetAllTests()
                signatureStrokes.removeAll()
                generatedPDFURL = nil
            } label: {
                Label(l10n.t("بدء فحص جهاز جديد (تصفير)", "Reset All Tests"), systemImage: "arrow.counterclockwise")
            }
            .buttonStyle(ProSecondaryButtonStyle(color: ProTheme.danger))
        }
        .proCard()
    }

    // MARK: - 4. All Tests Breakdown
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

    // MARK: - 5. Phase 2 Placeholder
    private var phase2PlaceholderCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "waveform.and.mic")
                .font(.title2)
                .foregroundColor(ProTheme.accent)
            VStack(alignment: .leading, spacing: 4) {
                Text(l10n.t("المرحلة 2: الصوت والكاميرا والأنتنة", "Phase 2: Audio, Camera & Antenna"))
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(ProTheme.textPrimary)
                    .arabicSafeText()
                Text(l10n.t("مجهز لإضافة اختبارات السماعات، الميكروفونات، العدسات، و Face ID / الشبكة.", "Structured slot ready for Speakers, Mics, Cameras, Face ID & Cellular tests."))
                    .font(.caption)
                    .foregroundColor(ProTheme.textSecondary)
                    .arabicSafeText()
            }
            Spacer()
        }
        .proCard(borderColor: ProTheme.accent.opacity(0.4))
    }

    private var scoreColor: Color {
        if store.scorePercentage >= 85 { return ProTheme.success }
        if store.scorePercentage >= 60 { return ProTheme.warning }
        return ProTheme.danger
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
