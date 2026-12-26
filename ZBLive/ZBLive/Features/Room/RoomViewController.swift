import UIKit

/// 直播間：上面影片（彈幕、控制列），下面主播資訊、聊天室、輸入框。
/// 橫向時只留影片。
final class RoomViewController: UIViewController {
    @IBOutlet private weak var contentStack: UIStackView!
    @IBOutlet private weak var playerView: PlayerView!
    @IBOutlet private weak var danmakuView: DanmakuView!
    @IBOutlet private weak var controlsView: UIView!
    @IBOutlet private weak var titleLabel: UILabel!
    @IBOutlet private weak var playButton: UIButton!
    @IBOutlet private weak var danmakuButton: UIButton!
    @IBOutlet private weak var fullscreenButton: UIButton!
    @IBOutlet private weak var spinner: UIActivityIndicatorView!
    @IBOutlet private weak var errorView: UIStackView!
    @IBOutlet private weak var errorLabel: UILabel!
    @IBOutlet private weak var panelView: UIView!
    @IBOutlet private weak var streamerLabel: UILabel!
    @IBOutlet private weak var detailLabel: UILabel!
    @IBOutlet private weak var followButton: UIButton!
    @IBOutlet private weak var chatTableView: UITableView!
    @IBOutlet private weak var inputField: UITextField!

    private static let chatCellID = "ChatCell"
    private static let chatLimit = 200

    private let room: Room
    private let roomPlayer = RoomPlayer()
    private let library = UserLibrary.shared
    private var messages: [ChatMessage] = []
    private var chatTask: Task<Void, Never>?
    private var hideControlsTask: Task<Void, Never>?
    private var foregroundToken: (any NSObjectProtocol)?

    private var isLandscape: Bool { traitCollection.verticalSizeClass == .compact }

    init?(coder: NSCoder, room: Room) {
        self.room = room
        super.init(coder: coder)
    }

    required init?(coder: NSCoder) {
        fatalError("請用 openRoom(_:) 打開直播間")
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .allButUpsideDown }
    override var prefersHomeIndicatorAutoHidden: Bool { isLandscape }

    // MARK: - 生命週期

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .dark

        // 📘 keyboardLayoutGuide（iOS 15+）：鍵盤沒出來時等於安全區底部，出來時跟著往上推。
        //    ≈ 以前要監聽 keyboardWillShow 通知再自己改 constraint。
        contentStack.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor).isActive = true

        chatTableView.register(UITableViewCell.self, forCellReuseIdentifier: Self.chatCellID)
        chatTableView.dataSource = self
        inputField.delegate = self

        playButton.setPreferredSymbolConfiguration(.init(pointSize: 34), forImageIn: .normal)

        showRoomInfo()
        showDanmakuSetting()

        // 📘 iOS 17+：轉向時 size class 會變，取代 traitCollectionDidChange
        registerForTraitChanges([UITraitVerticalSizeClass.self]) { (self: Self, _: UITraitCollection) in
            self.updateForOrientation()
        }
        foregroundToken = NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.roomPlayer.resumeIfNeeded() }
        }

        if !room.isMine { library.recordVisit(room.id) }
        playerView.player = roomPlayer.player
        roomPlayer.onStateChange = { [weak self] state in self?.show(state) }
        show(.loading)
        roomPlayer.load(room.streamURL)
    }

    override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        updateForOrientation()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // 看直播時不要自動鎖定螢幕
        UIApplication.shared.isIdleTimerDisabled = true
        startChat()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        UIApplication.shared.isIdleTimerDisabled = false
        chatTask?.cancel()
        hideControlsTask?.cancel()
        roomPlayer.stop()
        if let foregroundToken { NotificationCenter.default.removeObserver(foregroundToken) }
    }

    // MARK: - 按鈕（在 Room.storyboard 連過來）

    @IBAction private func closeTapped(_ sender: UIButton) {
        dismiss(animated: true)
    }

    @IBAction private func playTapped(_ sender: UIButton) {
        roomPlayer.togglePlayback()
    }

    @IBAction private func retryTapped(_ sender: UIButton) {
        roomPlayer.load(room.streamURL)
    }

    @IBAction private func danmakuTapped(_ sender: UIButton) {
        library.isDanmakuVisible.toggle()
        showDanmakuSetting()
        scheduleHideControls()
    }

    @IBAction private func fullscreenTapped(_ sender: UIButton) {
        // 📘 iOS 16+ 用這個請系統轉向；以前常見的 UIDevice.setValue(orientation) 已經沒用了
        let target: UIInterfaceOrientationMask = isLandscape ? .portrait : .landscapeRight
        view.window?.windowScene?.requestGeometryUpdate(.iOS(interfaceOrientations: target))
    }

    @IBAction private func followTapped(_ sender: UIButton) {
        library.toggleFollow(room.id)
        showFollowState()
    }

    @IBAction private func sendTapped(_ sender: UIButton) {
        sendMessage()
    }

    @IBAction private func playerTapped(_ sender: UITapGestureRecognizer) {
        if inputField.isFirstResponder {
            view.endEditing(true)
        } else {
            setControls(visible: controlsView.isHidden)
        }
    }

    // MARK: - 畫面

    private func showRoomInfo() {
        titleLabel.text = room.title
        streamerLabel.text = room.streamer
        detailLabel.text = room.isMine ? "從開播設定的觀看網址播放" : "\(ViewerCount.text(room.viewers)) 人在看 · \(room.city)"
        followButton.isHidden = room.isMine
        showFollowState()
    }

    private func showFollowState() {
        let isFollowing = library.isFollowing(room.id)
        var configuration: UIButton.Configuration = isFollowing ? .gray() : .filled()
        configuration.title = isFollowing ? "已追蹤" : "追蹤"
        configuration.image = UIImage(systemName: isFollowing ? "heart.fill" : "heart")
        configuration.imagePadding = 4
        configuration.cornerStyle = .capsule
        configuration.buttonSize = .small
        followButton.configuration = configuration
    }

    private func showDanmakuSetting() {
        let isVisible = library.isDanmakuVisible
        danmakuView.isHidden = !isVisible
        if !isVisible { danmakuView.clear() }
        danmakuButton.setImage(UIImage(systemName: isVisible ? "text.bubble.fill" : "text.bubble"), for: .normal)
        danmakuButton.accessibilityLabel = isVisible ? "關閉彈幕" : "打開彈幕"
    }

    private func show(_ state: RoomPlayer.State) {
        if state == .loading { spinner.startAnimating() } else { spinner.stopAnimating() }

        if case .failed(let message) = state {
            errorLabel.text = message
            errorView.isHidden = false
            playButton.isHidden = true
        } else {
            errorView.isHidden = true
            playButton.isHidden = state == .loading
        }

        let isPaused = state == .paused
        playButton.setImage(UIImage(systemName: isPaused ? "play.fill" : "pause.fill"), for: .normal)
        playButton.accessibilityLabel = isPaused ? "播放" : "暫停"
        setControls(visible: true)
    }

    private func setControls(visible: Bool) {
        controlsView.isHidden = !visible
        hideControlsTask?.cancel()
        if visible { scheduleHideControls() }
    }

    /// 播放中 4 秒沒動作就收起控制列
    private func scheduleHideControls() {
        hideControlsTask?.cancel()
        guard roomPlayer.state == .playing, !UIAccessibility.isVoiceOverRunning else { return }
        hideControlsTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            self?.controlsView.isHidden = true
        }
    }

    private func updateForOrientation() {
        // 📘 影片和下面的面板放在同一個 UIStackView：面板藏起來，影片就自動填滿。
        //    影片 16:9 的 constraint 優先度是 999，橫向時會讓步，不用自己開關 constraint。
        panelView.isHidden = isLandscape
        if isLandscape { view.endEditing(true) }
        let symbol = isLandscape ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right"
        fullscreenButton.setImage(UIImage(systemName: symbol), for: .normal)
        fullscreenButton.accessibilityLabel = isLandscape ? "離開全螢幕" : "全螢幕"
        danmakuView.clear()
        setNeedsUpdateOfHomeIndicatorAutoHidden()
    }

    // MARK: - 聊天室

    private func startChat() {
        guard chatTask == nil else { return }
        chatTask = Task { [weak self] in
            for await message in ChatFeed.messages() {
                self?.receive(message)
            }
        }
    }

    private func sendMessage() {
        guard let message = ChatMessage.mine(inputField.text ?? "") else { return }
        inputField.text = ""
        receive(message)
    }

    private func receive(_ message: ChatMessage) {
        // 正在往上翻舊訊息時，不要把人拉回最下面；自己送出的一定要看得到
        let distanceToBottom = chatTableView.contentSize.height - chatTableView.contentOffset.y - chatTableView.bounds.height
        let shouldScroll = distanceToBottom < 60 || message.kind == .me

        messages.append(message)
        if messages.count > Self.chatLimit { messages.removeFirst(messages.count - Self.chatLimit) }
        chatTableView.reloadData()
        if shouldScroll {
            chatTableView.scrollToRow(at: IndexPath(row: messages.count - 1, section: 0), at: .bottom, animated: false)
        }
        if message.kind != .system { danmakuView.fire(message) }
    }
}

extension RoomViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        messages.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: Self.chatCellID, for: indexPath)
        let message = messages[indexPath.row]

        let nameColor: UIColor = switch message.kind {
        case .system: .secondaryLabel
        case .viewer: .systemTeal
        case .me: .systemYellow
        }
        let text = NSMutableAttributedString(string: "\(message.sender)：", attributes: [.foregroundColor: nameColor])
        text.append(NSAttributedString(string: message.text, attributes: [.foregroundColor: UIColor.label]))

        // 📘 contentConfiguration（iOS 14+）取代 cell.textLabel
        var content = cell.defaultContentConfiguration()
        content.attributedText = text
        content.textProperties.font = .preferredFont(forTextStyle: .subheadline)
        content.directionalLayoutMargins = .init(top: 4, leading: 0, bottom: 4, trailing: 0)
        cell.contentConfiguration = content
        cell.backgroundColor = .clear
        return cell
    }
}

extension RoomViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        sendMessage()
        return false
    }
}
