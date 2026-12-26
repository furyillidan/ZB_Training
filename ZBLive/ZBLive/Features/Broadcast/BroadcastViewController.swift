import HaishinKit
import UIKit

/// 開播畫面：整頁都是相機預覽，上面蓋按鈕。
final class BroadcastViewController: UIViewController {
    @IBOutlet private weak var previewContainer: UIView!
    @IBOutlet private weak var statusLabel: UILabel!
    @IBOutlet private weak var settingsButton: UIButton!
    @IBOutlet private weak var flipButton: UIButton!
    @IBOutlet private weak var muteButton: UIButton!
    @IBOutlet private weak var liveButton: UIButton!
    @IBOutlet private weak var messageView: UIStackView!
    @IBOutlet private weak var messageLabel: UILabel!
    @IBOutlet private weak var openSettingsButton: UIButton!

    private static let settingsSegue = "settings"

    private let broadcaster = Broadcaster()
    private let preview = MTHKView(frame: .zero)
    private var clockTask: Task<Void, Never>?
    private var backgroundToken: (any NSObjectProtocol)?

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .dark

        preview.videoGravity = .resizeAspectFill
        preview.frame = previewContainer.bounds
        preview.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        previewContainer.addSubview(preview)
        mirrorPreviewIfNeeded()

        broadcaster.onStateChange = { [weak self] state in self?.show(state) }
        broadcaster.onError = { [weak self] message in self?.showAlert(message) }
        show(broadcaster.state)

        // 進背景後系統會關掉相機，觀眾只會看到停住的畫面，所以直接結束
        backgroundToken = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.stopForBackground() }
        }

        Task { await broadcaster.prepare(preview: preview) }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        UIApplication.shared.isIdleTimerDisabled = true
    }

    // MARK: - 按鈕（在 Broadcast.storyboard 連過來）

    @IBAction private func closeTapped(_ sender: UIButton) {
        guard case .live = broadcaster.state else { return close() }
        let alert = UIAlertController(title: "結束直播？", message: nil, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "繼續直播", style: .cancel))
        alert.addAction(UIAlertAction(title: "結束", style: .destructive) { [weak self] _ in self?.close() })
        present(alert, animated: true)
    }

    @IBAction private func liveTapped(_ sender: UIButton) {
        switch broadcaster.state {
        case .ready:
            let settings = BroadcastSettingsStore.load()
            // 還沒設定過就先帶去填
            guard settings.problem == nil else {
                performSegue(withIdentifier: Self.settingsSegue, sender: self)
                return
            }
            Task { await broadcaster.start(settings) }
        case .connecting, .live:
            Task { await broadcaster.stop() }
        case .preparing, .unavailable:
            break
        }
    }

    @IBAction private func flipTapped(_ sender: UIButton) {
        flipButton.isEnabled = false
        Task {
            if await broadcaster.flipCamera() { mirrorPreviewIfNeeded() }
            flipButton.isEnabled = true
        }
    }

    @IBAction private func muteTapped(_ sender: UIButton) {
        Task {
            await broadcaster.toggleMute()
            let isMuted = broadcaster.isMuted
            muteButton.setImage(UIImage(systemName: isMuted ? "mic.slash.fill" : "mic.fill"), for: .normal)
            muteButton.accessibilityLabel = isMuted ? "打開麥克風" : "靜音"
        }
    }

    @IBAction private func openSettingsTapped(_ sender: UIButton) {
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
    }

    // MARK: - 畫面

    private func show(_ state: Broadcaster.State) {
        clockTask?.cancel()

        var title = "開始直播"
        var color = UIColor.systemRed
        var canUseCamera = true
        var isIdle = true
        messageView.isHidden = true

        switch state {
        case .preparing:
            statusLabel.text = "準備中…"
            canUseCamera = false
        case .unavailable(let message, let canOpenSettings):
            statusLabel.text = "無法開播"
            messageLabel.text = message
            openSettingsButton.isHidden = !canOpenSettings
            messageView.isHidden = false
            canUseCamera = false
        case .ready:
            statusLabel.text = "尚未開播"
        case .connecting:
            statusLabel.text = "連線中…"
            title = "取消"
            color = .systemGray
            isIdle = false
        case .live(let since):
            title = "結束直播"
            color = .systemGray
            isIdle = false
            startClock(since: since)
        }

        var configuration = UIButton.Configuration.filled()
        configuration.title = title
        configuration.baseBackgroundColor = color
        configuration.cornerStyle = .capsule
        configuration.buttonSize = .large
        liveButton.configuration = configuration
        liveButton.isEnabled = canUseCamera
        flipButton.isEnabled = canUseCamera
        muteButton.isEnabled = canUseCamera
        settingsButton.isEnabled = isIdle
    }

    private func startClock(since: Date) {
        clockTask = Task { [weak self] in
            while !Task.isCancelled {
                self?.statusLabel.text = "● 直播中 \(LiveDuration.text(Int(Date().timeIntervalSince(since))))"
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    /// 自拍時預覽像照鏡子比較習慣；只翻預覽，觀眾看到的字還是正的
    private func mirrorPreviewIfNeeded() {
        preview.transform = broadcaster.isUsingFrontCamera ? CGAffineTransform(scaleX: -1, y: 1) : .identity
    }

    private func stopForBackground() {
        switch broadcaster.state {
        case .connecting, .live:
            Task {
                await broadcaster.stop()
                showAlert("App 進到背景，直播已經結束")
            }
        case .preparing, .unavailable, .ready:
            break
        }
    }

    private func close() {
        clockTask?.cancel()
        UIApplication.shared.isIdleTimerDisabled = false
        if let backgroundToken { NotificationCenter.default.removeObserver(backgroundToken) }
        // 畫面先關，收尾在後面跑完（Task 會留住 broadcaster）
        Task { [broadcaster] in await broadcaster.shutDown() }
        dismiss(animated: true)
    }

    private func showAlert(_ message: String) {
        guard presentedViewController == nil else { return }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "好", style: .cancel))
        present(alert, animated: true)
    }
}
