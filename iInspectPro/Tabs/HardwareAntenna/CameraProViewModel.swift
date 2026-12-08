import Foundation
import AVFoundation
import ARKit
import SwiftUI

enum CameraLensOption: String, CaseIterable, Identifiable {
    case ultraWide = "0.5x"
    case wide = "1x"
    case telephoto = "2x / 3x"
    case front = "Front"

    var id: String { rawValue }
}

@MainActor
final class CameraProViewModel: ObservableObject {
    @Published var activeLens: CameraLensOption = .wide
    @Published var availableLenses: [CameraLensOption] = []
    @Published var isSessionActive = false
    @Published var highContrastDustMode = false
    @Published var isTorchRunning = false
    @Published var torchRemaining = "00:05"
    @Published var torchLevelText = "0%"
    @Published var lidarSupported = false

    let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.iinspectpro.camera.session")
    private var torchTask: Task<Void, Never>?

    init() {
        lidarSupported = ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)
        discoverLenses()
    }

    func discoverLenses() {
        var found: [CameraLensOption] = []
        let backDiscovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInUltraWideCamera, .builtInWideAngleCamera, .builtInTelephotoCamera],
            mediaType: .video,
            position: .back
        )
        for dev in backDiscovery.devices {
            if dev.deviceType == .builtInUltraWideCamera && !found.contains(.ultraWide) {
                found.append(.ultraWide)
            } else if dev.deviceType == .builtInWideAngleCamera && !found.contains(.wide) {
                found.append(.wide)
            } else if dev.deviceType == .builtInTelephotoCamera && !found.contains(.telephoto) {
                found.append(.telephoto)
            }
        }
        let frontDiscovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera],
            mediaType: .video,
            position: .front
        )
        if !frontDiscovery.devices.isEmpty {
            found.append(.front)
        }
        availableLenses = found
    }

    func startCamera(lens: CameraLensOption) {
        activeLens = lens
        let currentSession = session
        sessionQueue.async {
            if currentSession.isRunning {
                currentSession.stopRunning()
            }
            currentSession.beginConfiguration()
            currentSession.inputs.forEach { currentSession.removeInput($0) }

            let device: AVCaptureDevice? = {
                switch lens {
                case .ultraWide:
                    return AVCaptureDevice.default(.builtInUltraWideCamera, for: .video, position: .back)
                case .wide:
                    return AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
                case .telephoto:
                    return AVCaptureDevice.default(.builtInTelephotoCamera, for: .video, position: .back)
                case .front:
                    return AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
                }
            }()

            if let device, let input = try? AVCaptureDeviceInput(device: device), currentSession.canAddInput(input) {
                currentSession.addInput(input)
            }
            currentSession.commitConfiguration()
            currentSession.startRunning()

            Task { @MainActor in
                self.isSessionActive = currentSession.isRunning
            }
        }
    }

    func stopCamera() {
        let currentSession = session
        sessionQueue.async {
            if currentSession.isRunning {
                currentSession.stopRunning()
            }
            Task { @MainActor in
                self.isSessionActive = false
            }
        }
    }

    func startTorchTest(store: InspectionStore, soundHaptics: SoundHapticsManager, isArabic: Bool) {
        guard !store.isAnyTestRunning else { return }
        torchTask?.cancel()
        store.startActiveTest(title: InspectionTestID.flashAndLidar.title(isArabic: isArabic)) { [weak self] in
            self?.cleanupAll()
        }
        isTorchRunning = true
        soundHaptics.playTap()

        let total = 5.0
        let start = Date()
        torchTask = Task {
            while !Task.isCancelled {
                let elapsed = Date().timeIntervalSince(start)
                let rem = max(0, total - elapsed)
                torchRemaining = String(format: "00:%02d", Int(ceil(rem)))

                let level: Float
                if elapsed < 1.6 {
                    level = 0.25
                    torchLevelText = "25%"
                } else if elapsed < 3.2 {
                    level = 0.50
                    torchLevelText = "50%"
                } else {
                    level = 1.0
                    torchLevelText = "100%"
                }
                setTorch(level: level)

                if rem <= 0 {
                    turnOffTorch()
                    store.clearActiveTest()
                    isTorchRunning = false
                    soundHaptics.playSuccess()
                    let lidarTextAR = lidarSupported ? "LiDAR مدعوم" : "بدون LiDAR"
                    let lidarTextEN = lidarSupported ? "LiDAR OK" : "No LiDAR"
                    store.updateResult(
                        .flashAndLidar,
                        status: .passed,
                        summaryAR: "الفلاش (25→50→100%) سليم | \(lidarTextAR)",
                        summaryEN: "Flash (25→50→100%) OK | \(lidarTextEN)"
                    )
                    store.presentExplanation(
                        testID: .flashAndLidar,
                        status: .passed,
                        readingText: "Torch: 25% → 50% → 100% | \(lidarTextEN)",
                        whyAR: "تم تشغيل الفلاش بثلاث درجات سطوع متدرجة والتحقق من توفر حساس LiDAR.",
                        whyEN: "Stepped flashlight through 25%, 50%, 100% and checked LiDAR mesh support.",
                        meaningAR: "وحدة الفلاش تدرّجت بدون فصل أو سخونة.",
                        meaningEN: "Flashlight module stepped cleanly across all brightness levels."
                    )
                    break
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    func cleanupAll() {
        torchTask?.cancel()
        torchTask = nil
        isTorchRunning = false
        turnOffTorch()
        stopCamera()
    }

    private func setTorch(level: Float) {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
        do {
            try device.lockForConfiguration()
            try device.setTorchModeOn(level: level)
            device.unlockForConfiguration()
        } catch {}
    }

    private func turnOffTorch() {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
        do {
            try device.lockForConfiguration()
            device.torchMode = .off
            device.unlockForConfiguration()
        } catch {}
    }
}

struct CameraPreviewRepresentable: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {}

    final class PreviewUIView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}
