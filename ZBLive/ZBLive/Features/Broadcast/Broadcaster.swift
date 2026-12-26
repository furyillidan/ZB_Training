import AVFoundation
import HaishinKit
import RTMPHaishinKit

/// 開播：相機、麥克風 → 編碼 → 用 RTMP 推到伺服器。
/// 📘 iOS 內建只有「看」HLS 的播放器，沒有推流功能，所以這裡用開源的 HaishinKit。
///    只有這個檔案認得它，之後想換別的套件，改這裡就好。
@MainActor
final class Broadcaster {
    enum State: Equatable {
        case preparing
        /// 沒有相機，或沒有權限
        case unavailable(String, canOpenSettings: Bool)
        case ready
        case connecting
        case live(since: Date)
    }

    var onStateChange: ((State) -> Void)?
    /// 連不上或中途斷線
    var onError: ((String) -> Void)?

    private(set) var state: State = .preparing {
        didSet {
            if state != oldValue { onStateChange?(state) }
        }
    }
    private(set) var isMuted = false
    private(set) var isUsingFrontCamera = true

    private let mixer = MediaMixer()
    private var connection: RTMPConnection?
    private var stream: RTMPStream?
    private var statusTask: Task<Void, Never>?
    /// 每次開始、停止都加一。await 回來後號碼不一樣，代表使用者已經改變主意。
    private var attempt = 0
    private var isShutDown = false

    // MARK: - 相機和麥克風

    func prepare(preview: MTHKView) async {
        guard camera(front: true) != nil else {
            state = .unavailable("這台裝置沒有相機，請用實機開播", canOpenSettings: false)
            return
        }
        let canUseCamera = await AVCaptureDevice.requestAccess(for: .video)
        let canUseMicrophone = await AVCaptureDevice.requestAccess(for: .audio)
        guard canUseCamera, canUseMicrophone else {
            state = .unavailable("開播需要相機和麥克風權限", canOpenSettings: true)
            return
        }
        // 等權限的時候可能已經關掉畫面了
        guard !isShutDown else { return }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .videoRecording, options: [.defaultToSpeaker])
            try session.setActive(true)
            await mixer.setSessionPreset(.hd1280x720)
            try await mixer.attachVideo(camera(front: isUsingFrontCamera))
            try await mixer.attachAudio(AVCaptureDevice.default(for: .audio))
        } catch {
            state = .unavailable("打不開相機或麥克風", canOpenSettings: false)
            return
        }
        await mixer.addOutput(preview)
        await mixer.startRunning()
        if isShutDown {
            await releaseDevices()
        } else {
            state = .ready
        }
    }

    /// 換前後鏡頭，回傳有沒有換成功
    func flipCamera() async -> Bool {
        guard let device = camera(front: !isUsingFrontCamera) else { return false }
        do {
            try await mixer.attachVideo(device)
        } catch {
            return false
        }
        isUsingFrontCamera.toggle()
        return true
    }

    func toggleMute() async {
        isMuted.toggle()
        var settings = await mixer.audioMixerSettings
        settings.isMuted = isMuted
        await mixer.setAudioMixerSettings(settings)
    }

    // MARK: - 推流

    func start(_ settings: BroadcastSettings) async {
        guard state == .ready else { return }
        attempt += 1
        let current = attempt
        state = .connecting

        // 每次開播都用新的連線，不用擔心上一次留下的狀態
        let connection = RTMPConnection()
        let stream = RTMPStream(connection: connection)
        self.connection = connection
        self.stream = stream

        do {
            // 直向 720p、每秒約 2.5 Mbps
            try await stream.setVideoSettings(VideoCodecSettings(
                videoSize: CGSize(width: 720, height: 1280), bitRate: 2_500_000))
            try await stream.setAudioSettings(AudioCodecSettings(bitRate: 128_000))
            await mixer.addOutput(stream)
            _ = try await connection.connect(settings.ingestURL)
            guard current == attempt else { return await disconnect(connection, stream) }
            _ = try await stream.publish(settings.streamKey)
            guard current == attempt else { return await disconnect(connection, stream) }

            state = .live(since: Date())
            watch(connection, attempt: current)
        } catch {
            await disconnect(connection, stream)
            guard current == attempt else { return }
            state = .ready
            onError?(Self.message(for: error))
        }
    }

    func stop() async {
        switch state {
        case .connecting, .live: break
        case .preparing, .unavailable, .ready: return
        }
        attempt += 1
        state = .ready
        statusTask?.cancel()
        if let connection, let stream { await disconnect(connection, stream) }
    }

    /// 關掉畫面時呼叫，之後這個物件就不能再用
    func shutDown() async {
        isShutDown = true
        await stop()
        await releaseDevices()
    }

    /// 開播後盯著連線，被伺服器切斷或網路斷了就通知
    private func watch(_ connection: RTMPConnection, attempt current: Int) {
        statusTask?.cancel()
        statusTask = Task { [weak self] in
            let events = await connection.status
            // 剛開始盯之前就斷了的話，不會再收到通知
            guard await connection.connected else {
                await self?.connectionLost(attempt: current)
                return
            }
            for await status in events {
                let isClosed = status.code == RTMPConnection.Code.connectClosed.rawValue
                    || status.code == RTMPConnection.Code.connectFailed.rawValue
                guard isClosed else { continue }
                await self?.connectionLost(attempt: current)
                return
            }
        }
    }

    private func connectionLost(attempt current: Int) async {
        guard current == attempt else { return } // 是自己按停止的
        await stop()
        onError?("直播中斷了，請檢查網路後再開播一次")
    }

    private func disconnect(_ connection: RTMPConnection, _ stream: RTMPStream) async {
        await mixer.removeOutput(stream)
        try? await connection.close()
        if self.connection === connection {
            self.connection = nil
            self.stream = nil
        }
    }

    private func releaseDevices() async {
        await mixer.stopRunning()
        try? await mixer.attachVideo(nil)
        try? await mixer.attachAudio(nil)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func camera(front: Bool) -> AVCaptureDevice? {
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: front ? .front : .back)
    }

    private static func message(for error: any Error) -> String {
        switch error {
        case RTMPConnection.Error.connectionTimedOut, RTMPConnection.Error.socketErrorOccurred:
            "連不上伺服器，請檢查推流網址和網路"
        case RTMPConnection.Error.requestFailed:
            "伺服器拒絕連線，請檢查推流網址"
        case RTMPStream.Error.requestFailed, RTMPStream.Error.requestTimedOut:
            "伺服器沒有接受這個串流，請檢查串流金鑰"
        default:
            "開播失敗，請再試一次"
        }
    }
}
