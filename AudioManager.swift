import AVFoundation
import Combine
import Foundation

/// Handles the glasses as a Bluetooth headset (HFP mic + A2DP/HFP speaker)
/// and records push-to-talk voice notes through whichever route iOS picks.
final class AudioManager: NSObject, ObservableObject {
    @Published var routeDescription: String = "尚未檢查"
    @Published var glassesOnRoute: Bool = false
    @Published var isRecording: Bool = false
    @Published var isPlaying: Bool = false
    @Published var lastRecordingURL: URL?
    @Published var statusMessage: String = ""

    private var recorder: AVAudioRecorder?
    private var player: AVAudioPlayer?

    override init() {
        super.init()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(routeChanged),
            name: AVAudioSession.routeChangeNotification,
            object: nil
        )
        refreshRoute()
    }

    func configureSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(
                .playAndRecord,
                mode: .voiceChat,
                options: [.allowBluetoothHFP, .allowBluetoothA2DP]
            )
            try session.setActive(true)
        } catch {
            statusMessage = "音訊設定失敗：\(error.localizedDescription)"
        }
        refreshRoute()
    }

    func refreshRoute() {
        let route = AVAudioSession.sharedInstance().currentRoute
        let inputs = route.inputs.map { $0.portName }
        let outputs = route.outputs.map { $0.portName }
        let all = inputs + outputs
        glassesOnRoute = all.contains {
            $0.localizedCaseInsensitiveContains("Xiaomi")
                || $0.localizedCaseInsensitiveContains("Glasses")
        }
        routeDescription = "輸入：\(inputs.joined(separator: ", "))｜輸出：\(outputs.joined(separator: ", "))"
    }

    @objc private func routeChanged() {
        DispatchQueue.main.async { self.refreshRoute() }
    }

    func requestMicPermission(completion: @escaping (Bool) -> Void) {
        AVAudioApplication.requestRecordPermission { granted in
            DispatchQueue.main.async { completion(granted) }
        }
    }

    func startRecording() {
        requestMicPermission { [weak self] granted in
            guard let self else { return }
            guard granted else {
                self.statusMessage = "沒有麥克風權限，請到設定裡開啟。"
                return
            }
            self.configureSession()
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("muse-voice-\(Int(Date().timeIntervalSince1970)).m4a")
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 16000,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]
            do {
                self.recorder = try AVAudioRecorder(url: url, settings: settings)
                self.recorder?.record()
                self.lastRecordingURL = url
                self.isRecording = true
                self.statusMessage = self.glassesOnRoute
                    ? "錄音中，聲音走眼鏡麥克風。"
                    : "錄音中，但目前沒偵測到眼鏡在音訊路徑上。"
            } catch {
                self.statusMessage = "錄音失敗：\(error.localizedDescription)"
            }
        }
    }

    func stopRecording() {
        recorder?.stop()
        recorder = nil
        isRecording = false
        statusMessage = "錄好了，可以播放確認，或分享到 Muse。"
        refreshRoute()
    }

    func playLastRecording() {
        guard let url = lastRecordingURL else { return }
        configureSession()
        do {
            player = try AVAudioPlayer(contentsOf: url)
            player?.delegate = self
            player?.play()
            isPlaying = true
        } catch {
            statusMessage = "播放失敗：\(error.localizedDescription)"
        }
    }

    func stopPlayback() {
        player?.stop()
        isPlaying = false
    }
}

extension AudioManager: AVAudioPlayerDelegate {
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async { self.isPlaying = false }
    }
}
