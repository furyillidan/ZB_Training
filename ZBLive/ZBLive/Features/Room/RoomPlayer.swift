import AVFoundation

/// 把 AVPlayer 的各種狀態整理成畫面看得懂的四種。
@MainActor
final class RoomPlayer {
    enum State: Equatable {
        case loading, playing, paused
        case failed(String)
    }

    let player = AVPlayer()
    var onStateChange: ((State) -> Void)?

    private(set) var state: State = .loading {
        didSet {
            if state != oldValue { onStateChange?(state) }
        }
    }

    /// 使用者想不想播（跟現在有沒有在播不一樣：可能正在緩衝，或被系統暫停）
    private var wantsToPlay = true
    private var failure: String?
    private var observations: [NSKeyValueObservation] = []
    private var tokens: [any NSObjectProtocol] = []

    func load(_ url: URL) {
        removeObservers()
        failure = nil
        state = .loading

        let item = AVPlayerItem(url: url)
        // 📘 KVO：AVPlayer 用這個方式通知狀態變了。可能不在主執行緒，所以用 Task 回到 MainActor。
        observations = [
            item.observe(\.status) { [weak self] _, _ in
                Task { @MainActor in self?.refresh() }
            },
            player.observe(\.timeControlStatus) { [weak self] _, _ in
                Task { @MainActor in self?.refresh() }
            },
        ]

        let center = NotificationCenter.default
        tokens = [
            // 示範影片有結尾，播完從頭再來；真的直播不會走到這裡
            center.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.restart() }
            },
            center.addObserver(forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.fail("直播中斷了") }
            },
        ]

        player.replaceCurrentItem(with: item)
        play()
    }

    func togglePlayback() {
        if state == .paused { play() } else { pause() }
    }

    func play() {
        wantsToPlay = true
        // 手機切到靜音也要有聲音
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        // 真的直播（長度不固定）暫停後再播，跳到最新的地方，不要接著看舊畫面
        if let item = player.currentItem, item.duration.isIndefinite, item.status == .readyToPlay {
            player.seek(to: .positiveInfinity)
        }
        player.play()
    }

    func pause() {
        wantsToPlay = false
        player.pause()
    }

    /// 進背景時系統會暫停影片，回來要自己接著播
    func resumeIfNeeded() {
        if wantsToPlay, failure == nil { play() }
    }

    func stop() {
        removeObservers()
        player.pause()
        player.replaceCurrentItem(with: nil)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func restart() {
        player.seek(to: .zero)
        if wantsToPlay { player.play() }
    }

    private func fail(_ message: String) {
        failure = message
        refresh()
    }

    private func refresh() {
        // 離開直播間後才跑到的更新不用理
        guard let item = player.currentItem else { return }
        if item.status == .failed {
            failure = item.error?.localizedDescription ?? "無法播放"
        }
        if let failure {
            state = .failed(failure)
            return
        }
        switch player.timeControlStatus {
        case .playing: state = .playing
        case .paused: state = .paused
        case .waitingToPlayAtSpecifiedRate: state = .loading
        @unknown default: state = .loading
        }
    }

    private func removeObservers() {
        observations.forEach { $0.invalidate() }
        observations = []
        tokens.forEach { NotificationCenter.default.removeObserver($0) }
        tokens = []
    }
}
