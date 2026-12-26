import UIKit

/// 「我的」分頁：開播設定、觀看紀錄、彈幕開關、版本
final class ProfileViewController: UITableViewController {
    private enum Row {
        case broadcastSettings, watchMine, history, clearHistory, danmaku, version
    }

    private static let cellID = "Cell"
    private let sections: [(title: String, rows: [Row])] = [
        ("開播", [.broadcastSettings, .watchMine]),
        ("觀看", [.history, .clearHistory]),
        ("播放", [.danmaku]),
        ("關於", [.version]),
    ]
    private let library = UserLibrary.shared

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: Self.cellID)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tableView.reloadData()
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        sections.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        sections[section].rows.count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        sections[section].title
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: Self.cellID, for: indexPath)
        var content = UIListContentConfiguration.valueCell()
        // cell 會重複使用，先還原
        cell.accessoryType = .none
        cell.accessoryView = nil
        cell.selectionStyle = .none

        switch sections[indexPath.section].rows[indexPath.row] {
        case .broadcastSettings:
            content.text = "開播設定"
            content.image = UIImage(systemName: "gearshape")
            cell.accessoryType = .disclosureIndicator
            cell.selectionStyle = .default
        case .watchMine:
            content.text = "看我的直播"
            content.image = UIImage(systemName: "play.tv")
            cell.accessoryType = .disclosureIndicator
            cell.selectionStyle = .default
        case .history:
            content.text = "觀看紀錄"
            content.secondaryText = "\(library.historyIDs.count)"
            content.image = UIImage(systemName: "clock")
            cell.accessoryType = .disclosureIndicator
            cell.selectionStyle = .default
        case .clearHistory:
            let canClear = !library.historyIDs.isEmpty
            content.text = "清除觀看紀錄"
            content.textProperties.color = canClear ? .systemRed : .tertiaryLabel
            content.image = UIImage(systemName: "trash")
            content.imageProperties.tintColor = canClear ? .systemRed : .tertiaryLabel
            cell.selectionStyle = canClear ? .default : .none
        case .danmaku:
            content.text = "顯示彈幕"
            content.image = UIImage(systemName: "text.bubble")
            let toggle = UISwitch()
            toggle.isOn = library.isDanmakuVisible
            toggle.accessibilityLabel = "顯示彈幕"
            toggle.addAction(UIAction { [weak self, weak toggle] _ in
                if let toggle { self?.library.isDanmakuVisible = toggle.isOn }
            }, for: .valueChanged)
            cell.accessoryView = toggle
        case .version:
            content.text = "版本"
            content.secondaryText = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            content.image = UIImage(systemName: "info.circle")
        }
        cell.contentConfiguration = content
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch sections[indexPath.section].rows[indexPath.row] {
        case .broadcastSettings:
            present(BroadcastSettingsViewController.makeInNavigation(), animated: true)
        case .watchMine:
            watchMine()
        case .history:
            if let list = RoomListViewController.make(source: .history, title: "觀看紀錄") {
                navigationController?.pushViewController(list, animated: true)
            }
        case .clearHistory:
            if !library.historyIDs.isEmpty { confirmClearHistory() }
        case .danmaku, .version:
            break
        }
    }

    private func watchMine() {
        if let url = BroadcastSettingsStore.load().playback {
            openRoom(.mine(streamURL: url))
            return
        }
        let alert = UIAlertController(title: "還沒填觀看網址", message: "先到「開播設定」填觀看網址，就能在這裡看自己的直播。", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "好", style: .cancel))
        present(alert, animated: true)
    }

    private func confirmClearHistory() {
        let alert = UIAlertController(title: "清除觀看紀錄？", message: "清除後沒辦法復原。", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "清除", style: .destructive) { [weak self] _ in
            self?.library.clearHistory()
            self?.tableView.reloadData()
        })
        present(alert, animated: true)
    }
}
