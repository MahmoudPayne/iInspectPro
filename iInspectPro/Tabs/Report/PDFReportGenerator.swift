import SwiftUI

struct PDFCertificateView: View {
    let store: InspectionStore
    let isArabic: Bool
    let signatureImage: UIImage?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.shopName.isEmpty ? "iInspect Pro" : store.shopName)
                        .font(.title2.bold())
                        .foregroundColor(.black)
                    if !store.shopPhone.isEmpty {
                        Text(store.shopPhone)
                            .font(.subheadline)
                            .foregroundColor(.gray)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text(isArabic ? "شهادة فحص آيفون معتمدة" : "Certified iPhone Inspection")
                        .font(.headline)
                        .foregroundColor(.blue)
                    Text(Date().formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundColor(.gray)
                }
            }

            Divider()

            // Device Summary
            VStack(alignment: .leading, spacing: 6) {
                Text(isArabic ? "بيانات الجهاز" : "Device Information")
                    .font(.headline)
                    .foregroundColor(.black)

                HStack {
                    Text("\(isArabic ? "الموديل" : "Model"): \(store.detectedSpec?.marketingName ?? store.hardwareIdentifier)")
                    Spacer()
                    Text("\(isArabic ? "التقييم النهائي" : "Final Score"): \(store.scorePercentage)%")
                        .bold()
                        .foregroundColor(store.scorePercentage >= 80 ? .green : .orange)
                }
                .font(.subheadline)

                if !store.extractedModelNumber.isEmpty || !store.extractedSerialNumber.isEmpty {
                    Text("Model: \(store.extractedModelNumber) | Serial: \(store.extractedSerialNumber)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                if !store.extractedIMEI1.isEmpty {
                    Text("IMEI 1: \(store.extractedIMEI1)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Divider()

            // Test Rows
            VStack(alignment: .leading, spacing: 6) {
                Text(isArabic ? "نتائج الفحص التفصيلية" : "Inspection Results")
                    .font(.headline)
                    .foregroundColor(.black)

                ForEach(InspectionTestID.allCases) { testID in
                    let rec = store.record(for: testID)
                    HStack {
                        Text(testID.title(isArabic: isArabic))
                            .font(.caption.bold())
                            .foregroundColor(.black)
                        Spacer()
                        Text(isArabic ? rec.summaryAR : rec.summaryEN)
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(isArabic ? rec.status.titleAR : rec.status.titleEN)
                            .font(.caption2.bold())
                            .foregroundColor(rec.status.color)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(rec.status.color.opacity(0.15))
                            .clipShape(Capsule())
                    }
                    .padding(.vertical, 2)
                }
            }

            if !store.inspectorNotes.isEmpty {
                Divider()
                Text("\(isArabic ? "ملاحظات الفاحص" : "Inspector Notes"): \(store.inspectorNotes)")
                    .font(.caption)
                    .foregroundColor(.black)
            }

            Divider()

            // Customer Signature
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(isArabic ? "توقيع العميل بالموافقة على حالة الجهاز:" : "Customer Signature:")
                        .font(.caption.bold())
                        .foregroundColor(.black)
                    if let signatureImage {
                        Image(uiImage: signatureImage)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 220, height: 70)
                            .border(Color.gray.opacity(0.4), width: 1)
                    } else {
                        Rectangle()
                            .stroke(Color.gray.opacity(0.4), lineWidth: 1)
                            .frame(width: 220, height: 60)
                    }
                }
                Spacer()
            }
        }
        .padding(24)
        .frame(width: 595) // A4 width in points
        .background(Color.white)
        .environment(\.layoutDirection, isArabic ? .rightToLeft : .leftToRight)
    }
}

enum PDFReportGenerator {
    @MainActor
    static func generatePDF(store: InspectionStore, isArabic: Bool, signatureImage: UIImage?) -> URL? {
        let content = PDFCertificateView(store: store, isArabic: isArabic, signatureImage: signatureImage)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2.0

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("iInspectPro-Report.pdf")
        renderer.render { size, context in
            var box = CGRect(origin: .zero, size: size)
            guard let pdf = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            pdf.beginPDFPage(nil)
            context(pdf)
            pdf.endPDFPage()
            pdf.closePDF()
        }
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }
}
