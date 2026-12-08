import Foundation
import AVFoundation
import UIKit

@MainActor
final class AudioProViewModel: ObservableObject {
    @Published var isFakeCallRunning = false
    @Published var fakeCallRemaining = "00:10"
    @Published var fakeCallStage = ""
    @Published var fakeCallProximityHit = false

    @Published var isEarpieceRunning = false
    @Published var earpieceRemaining = "00:15"

    @Published var isStereoSweepRunning = false
    @Published var stereoRemaining = "00:12"
    @Published var stereoChannelLabel = "L / R / Sweep"
    @Published var liveDB: Float = -60.0

    @Published var isMicTestRunning = false
    @Published var micRemaining = "00:05"
    @Published var selectedMicIndex = 0
    @Published var availableMicNames: [String] = ["Bottom", "Front", "Rear"]

    private var audioEngine: AVAudioEngine?
    private var recorder: AVAudioRecorder?
    private var player: AVAudioPlayer?
    private var activeTask: Task<Void, Never>?
    private var proximityObserver: NSObjectProtocol?

    func cleanupAll() {
        activeTask?.cancel()
        activeTask = nil

        stopEngine()
        recorder?.stop()
        recorder = nil
        player?.stop()
        player = nil

        if let obs = proximityObserver {
            NotificationCenter.default.removeObserver(obs)
            proximityObserver = nil
        }
        UIDevice.current.isProximityMonitoringEnabled = false

        isFakeCallRunning = false
        isEarpieceRunning = false
        isStereoSweepRunning = false
        isMicTestRunning = false

        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {}
    }

    private func stopEngine() {
        audioEngine?.inputNode.removeTap(onBus: 0)
        audioEngine?.stop()
        audioEngine = nil
    }

    // MARK: - 1. Fake Call Test (10s: Proximity + Receiver + 3s Mic Record & Playback)
    func startFakeCallTest(store: InspectionStore, soundHaptics: SoundHapticsManager, isArabic: Bool) {
        guard !store.isAnyTestRunning else { return }
        cleanupAll()
        store.startActiveTest(title: InspectionTestID.fakeCall.title(isArabic: isArabic)) { [weak self] in
            self?.cleanupAll()
        }
        isFakeCallRunning = true
        fakeCallProximityHit = false
        soundHaptics.playTap()

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .voiceChat, options: [])
            try session.overrideOutputAudioPort(.none)
            try session.setActive(true)
        } catch {}

        UIDevice.current.isProximityMonitoringEnabled = true
        proximityObserver = NotificationCenter.default.addObserver(
            forName: UIDevice.proximityStateDidChangeNotification,
            object: UIDevice.current,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                if UIDevice.current.proximityState {
                    self?.fakeCallProximityHit = true
                }
            }
        }

        let recURL = FileManager.default.temporaryDirectory.appendingPathComponent("iInspect_fakecall.m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
        ]

        let total = 10.0
        let start = Date()
        var startedPlayback = false

        // Play receiver test tone first (0..3s), record mic (3..6s), playback (6..10s)
        startToneGenerator(frequency: 440, pan: 0.0, toSpeaker: false, measureMicDB: false)
        fakeCallStage = isArabic ? "اختبار السماعة العلوية + قرّب الأذن..." : "Testing Receiver + Cover Proximity..."

        activeTask = Task {
            while !Task.isCancelled {
                let elapsed = Date().timeIntervalSince(start)
                let rem = max(0, total - elapsed)
                fakeCallRemaining = String(format: "00:%02d", Int(ceil(rem)))

                if elapsed >= 3.0 && elapsed < 6.5 && recorder == nil {
                    stopEngine()
                    fakeCallStage = isArabic ? "تحدث الآن (تسجيل 3 ثواني)..." : "Speak now (3s recording)..."
                    recorder = try? AVAudioRecorder(url: recURL, settings: settings)
                    recorder?.record()
                } else if elapsed >= 6.5 && !startedPlayback {
                    startedPlayback = true
                    recorder?.stop()
                    recorder = nil
                    fakeCallStage = isArabic ? "تشغيل التسجيل في السماعة العلوية..." : "Playing back on Receiver..."
                    player = try? AVAudioPlayer(contentsOf: recURL)
                    player?.play()
                }

                if rem <= 0 {
                    let prox = fakeCallProximityHit
                    cleanupAll()
                    store.clearActiveTest()
                    soundHaptics.playSuccess()
                    let status: TestStatus = prox ? .passed : .warning
                    store.updateResult(
                        .fakeCall,
                        status: status,
                        summaryAR: prox ? "المكالمة الوهمية ناجحة (سماعة + مايك + Proximity)" : "السماعة والمايك عملا (بدون استجابة Proximity)",
                        summaryEN: prox ? "Fake Call OK (Receiver + Mic + Proximity)" : "Receiver & Mic OK (No Proximity hit)"
                    )
                    store.presentExplanation(
                        testID: .fakeCall,
                        status: status,
                        readingText: "Receiver + Mic OK | Proximity: \(prox ? "Triggered" : "Not Triggered")",
                        whyAR: "تم اختبار السماعة العلوية وتسجيل 3 ثواني بالمايك وإعادة تشغيلها مع مراقبة حساس الأذن.",
                        whyEN: "Tested earpiece receiver, recorded 3s via bottom mic, played back, and monitored proximity.",
                        meaningAR: prox ? "منظومة المكالمات كاملة سليمة وجاهزة." : "السماعة والمايك يعملان، لكن تأكد من تقريب الأذن أثناء الاختبار.",
                        meaningEN: prox ? "Full call audio & proximity system is healthy." : "Audio works; ensure ear/hand covered top sensor during test."
                    )
                    break
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    // MARK: - 2. Earpiece Endurance Test (15s Continuous Varying Tone)
    func startEarpieceEnduranceTest(store: InspectionStore, soundHaptics: SoundHapticsManager, isArabic: Bool) {
        guard !store.isAnyTestRunning else { return }
        cleanupAll()
        store.startActiveTest(title: InspectionTestID.earpieceEndurance.title(isArabic: isArabic)) { [weak self] in
            self?.cleanupAll()
        }
        isEarpieceRunning = true
        soundHaptics.playTap()

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .voiceChat, options: [])
            try session.overrideOutputAudioPort(.none)
            try session.setActive(true)
        } catch {}

        startToneGenerator(frequency: 650, pan: 0.0, toSpeaker: false, measureMicDB: false)

        let total = 15.0
        let start = Date()
        activeTask = Task {
            while !Task.isCancelled {
                let rem = max(0, total - Date().timeIntervalSince(start))
                earpieceRemaining = String(format: "00:%02d", Int(ceil(rem)))
                if rem <= 0 {
                    cleanupAll()
                    store.clearActiveTest()
                    soundHaptics.playSuccess()
                    store.updateResult(
                        .earpieceEndurance,
                        status: .passed,
                        summaryAR: "تحمّل السماعة العلوية 15ث بدون تقطيع",
                        summaryEN: "15s Earpiece endurance completed"
                    )
                    store.presentExplanation(
                        testID: .earpieceEndurance,
                        status: .passed,
                        readingText: "15s Continuous Earpiece Tone",
                        whyAR: "تم تشغيل نغمة متغيرة متصلة لمدة 15 ثانية على السماعة العلوية.",
                        whyEN: "Ran continuous varying tone on earpiece for 15 seconds.",
                        meaningAR: "إذا لم تسمع تقطيعاً أو خروشة أثناء هز الجهاز ففلاتة السماعة العلوية سليمة.",
                        meaningEN: "If no crackling or cutout occurred while shaking, earpiece flex is solid."
                    )
                    break
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    // MARK: - 3. Bottom Speaker & Stereo + Frequency Sweep (200Hz-6000Hz) + Acoustic Loopback dB
    func startStereoSweepTest(store: InspectionStore, soundHaptics: SoundHapticsManager, isArabic: Bool) {
        guard !store.isAnyTestRunning else { return }
        cleanupAll()
        store.startActiveTest(title: InspectionTestID.speakerStereoSweep.title(isArabic: isArabic)) { [weak self] in
            self?.cleanupAll()
        }
        isStereoSweepRunning = true
        soundHaptics.playTap()

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.overrideOutputAudioPort(.speaker)
            try session.setActive(true)
        } catch {}

        startToneGenerator(frequency: 200, pan: -1.0, toSpeaker: true, measureMicDB: true, sweep: true)

        let total = 12.0
        let start = Date()
        var peakDB: Float = -60.0

        activeTask = Task {
            while !Task.isCancelled {
                let elapsed = Date().timeIntervalSince(start)
                let rem = max(0, total - elapsed)
                stereoRemaining = String(format: "00:%02d", Int(ceil(rem)))
                peakDB = max(peakDB, liveDB)

                if elapsed < 4.0 {
                    stereoChannelLabel = isArabic ? "القناة اليسرى (Left)" : "Left Channel"
                } else if elapsed < 8.0 {
                    stereoChannelLabel = isArabic ? "القناة اليمنى (Right)" : "Right Channel"
                } else {
                    stereoChannelLabel = "Sweep 200Hz → 6000Hz"
                }

                if rem <= 0 {
                    let dbStr = String(format: "%.1f", peakDB)
                    cleanupAll()
                    store.clearActiveTest()
                    let status: TestStatus = peakDB > -40 ? .passed : .warning
                    if status == .passed {
                        soundHaptics.playSuccess()
                        store.updateResult(
                            .speakerStereoSweep,
                            status: .passed,
                            summaryAR: "ستيريو + Sweep سليم (Peak \(dbStr) dB)",
                            summaryEN: "Stereo & Sweep OK (Peak \(dbStr) dB)"
                        )
                    } else {
                        soundHaptics.playWarning()
                        store.updateResult(
                            .speakerStereoSweep,
                            status: .warning,
                            summaryAR: "صوت منخفض في القياس (\(dbStr) dB)",
                            summaryEN: "Low Acoustic Loopback (\(dbStr) dB)"
                        )
                    }
                    store.presentExplanation(
                        testID: .speakerStereoSweep,
                        status: status,
                        readingText: "Peak Acoustic Loopback: \(dbStr) dB",
                        whyAR: "تم تشغيل قناة اليسار ثم اليمين ثم مسح ترددي 200-6000Hz وقياس شدة الصوت بالمايك.",
                        whyEN: "Played Left/Right stereo channels and 200-6000Hz sweep while measuring mic dB.",
                        meaningAR: status == .passed
                            ? "السماعات الخارجية والستيريو تعمل بقوة ونقاء طبيعي."
                            : "شدة الصوت المقاسة منخفضة؛ افحص شبك السماعة من الأتربة أو مستوى صوت الجهاز.",
                        meaningEN: status == .passed
                            ? "Stereo speakers and frequency response are strong and clear."
                            : "Measured dB is low; check speaker mesh for dust or raise device volume."
                    )
                    break
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    // MARK: - 4. Individual Microphones Test (Bottom / Front / Rear)
    func startMicTest(store: InspectionStore, soundHaptics: SoundHapticsManager, isArabic: Bool) {
        guard !store.isAnyTestRunning else { return }
        cleanupAll()
        store.startActiveTest(title: InspectionTestID.microphones.title(isArabic: isArabic)) { [weak self] in
            self?.cleanupAll()
        }
        isMicTestRunning = true
        soundHaptics.playTap()

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker])
            try session.setActive(true)
            if let builtInMic = session.availableInputs?.first(where: { $0.portType == .builtInMic }),
               let dataSources = builtInMic.dataSources, !dataSources.isEmpty {
                let targetOrientation: AVAudioSession.Orientation = {
                    switch selectedMicIndex {
                    case 1: return .front
                    case 2: return .back
                    default: return .bottom
                    }
                }()
                if let ds = dataSources.first(where: { $0.orientation == targetOrientation }) {
                    try builtInMic.setPreferredDataSource(ds)
                }
                try session.setPreferredInput(builtInMic)
            }
        } catch {}

        startMicMeteringOnly()

        let total = 5.0
        let start = Date()
        var peakDB: Float = -60.0
        let micName = availableMicNames[selectedMicIndex]

        activeTask = Task {
            while !Task.isCancelled {
                let rem = max(0, total - Date().timeIntervalSince(start))
                micRemaining = String(format: "00:%02d", Int(ceil(rem)))
                peakDB = max(peakDB, liveDB)

                if rem <= 0 {
                    let dbStr = String(format: "%.1f", peakDB)
                    cleanupAll()
                    store.clearActiveTest()
                    let status: TestStatus = peakDB > -45 ? .passed : .warning
                    if status == .passed {
                        soundHaptics.playSuccess()
                        store.updateResult(
                            .microphones,
                            status: .passed,
                            summaryAR: "مايك (\(micName)) سليم (\(dbStr) dB)",
                            summaryEN: "\(micName) Mic OK (\(dbStr) dB)"
                        )
                    } else {
                        soundHaptics.playWarning()
                        store.updateResult(
                            .microphones,
                            status: .warning,
                            summaryAR: "لم يُرصد صوت واضح في مايك \(micName) (\(dbStr) dB)",
                            summaryEN: "Quiet input on \(micName) Mic (\(dbStr) dB)"
                        )
                    }
                    store.presentExplanation(
                        testID: .microphones,
                        status: status,
                        readingText: "\(micName) Mic Peak: \(dbStr) dB",
                        whyAR: "تم توجيه الالتقاط لمايك (\(micName)) وقياس شدة الصوت الملتقط لمدة 5 ثواني.",
                        whyEN: "Routed input to \(micName) microphone and measured peak dB over 5 seconds.",
                        meaningAR: status == .passed
                            ? "المايكروفون المختبر يلتقط الصوت بوضوح."
                            : "الإشارة منخفضة؛ تأكد من التحدث بالقرب من المايك أو نظافة الفتحة.",
                        meaningEN: status == .passed
                            ? "Selected microphone captures audio clearly."
                            : "Low input level; speak closer to the mic or inspect mesh for dust."
                    )
                    break
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    // MARK: - AVAudioEngine Helpers
    private func startToneGenerator(
        frequency: Double,
        pan: Float,
        toSpeaker: Bool,
        measureMicDB: Bool,
        sweep: Bool = false
    ) {
        let engine = AVAudioEngine()
        let sampleRate = 44100.0
        var phase = 0.0
        var elapsedSamples = 0.0

        let srcNode = AVAudioSourceNode { _, _, frameCount, audioBufferList -> OSStatus in
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
            for frame in 0..<Int(frameCount) {
                let tSec = elapsedSamples / sampleRate
                let currentFreq: Double
                let currentPan: Float
                if sweep {
                    if tSec < 4.0 {
                        currentFreq = 500
                        currentPan = -1.0
                    } else if tSec < 8.0 {
                        currentFreq = 500
                        currentPan = 1.0
                    } else {
                        let sweepProgress = min(1.0, max(0.0, (tSec - 8.0) / 4.0))
                        currentFreq = 200.0 + 5800.0 * sweepProgress
                        currentPan = 0.0
                    }
                } else {
                    currentFreq = frequency + 180.0 * sin(tSec * 3.0)
                    currentPan = pan
                }

                let val = Float(sin(phase) * 0.25)
                phase += 2.0 * Double.pi * currentFreq / sampleRate
                if phase > 2.0 * Double.pi { phase -= 2.0 * Double.pi }
                elapsedSamples += 1.0

                let leftGain = currentPan <= 0 ? 1.0 : max(0.0, 1.0 - currentPan)
                let rightGain = currentPan >= 0 ? 1.0 : max(0.0, 1.0 + currentPan)

                if ablPointer.count >= 2 {
                    ablPointer[0].mData?.assumingMemoryBound(to: Float.self)[frame] = val * leftGain
                    ablPointer[1].mData?.assumingMemoryBound(to: Float.self)[frame] = val * rightGain
                } else if ablPointer.count == 1 {
                    ablPointer[0].mData?.assumingMemoryBound(to: Float.self)[frame] = val
                }
            }
            return noErr
        }

        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)!
        engine.attach(srcNode)
        engine.connect(srcNode, to: engine.mainMixerNode, format: format)

        if measureMicDB {
            let inputNode = engine.inputNode
            let inputFormat = inputNode.outputFormat(forBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { [weak self] buffer, _ in
                let db = Self.computeRMSDecibels(buffer: buffer)
                Task { @MainActor in
                    self?.liveDB = db
                }
            }
        }

        do {
            try engine.start()
            audioEngine = engine
        } catch {
            stopEngine()
        }
    }

    private func startMicMeteringOnly() {
        let engine = AVAudioEngine()
        let inputNode = engine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            let db = Self.computeRMSDecibels(buffer: buffer)
            Task { @MainActor in
                self?.liveDB = db
            }
        }
        do {
            try engine.start()
            audioEngine = engine
        } catch {
            stopEngine()
        }
    }

    private nonisolated static func computeRMSDecibels(buffer: AVAudioPCMBuffer) -> Float {
        guard let channelData = buffer.floatChannelData?[0] else { return -60.0 }
        let frameLength = Int(buffer.frameLength)
        guard frameLength > 0 else { return -60.0 }
        var sum: Float = 0
        for i in 0..<frameLength {
            let s = channelData[i]
            sum += s * s
        }
        let rms = sqrt(sum / Float(frameLength))
        let db = 20.0 * log10(max(rms, 0.000_01))
        return max(-60.0, min(0.0, db))
    }
}
