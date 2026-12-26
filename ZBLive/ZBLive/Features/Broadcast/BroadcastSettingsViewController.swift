import UIKit

/// 填推流網址、串流金鑰、觀看網址
final class BroadcastSettingsViewController: UIViewController {
    @IBOutlet private weak var scrollView: UIScrollView!
    @IBOutlet private weak var ingestField: UITextField!
    @IBOutlet private weak var keyField: UITextField!
    @IBOutlet private weak var playbackField: UITextField!

    /// 從「我的」分頁打開
    static func makeInNavigation() -> UIViewController {
        UIStoryboard(name: "Broadcast", bundle: nil).instantiateViewController(withIdentifier: "BroadcastSettings")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        scrollView.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor).isActive = true

        let settings = BroadcastSettingsStore.load()
        ingestField.text = settings.ingestURL
        keyField.text = settings.streamKey
        playbackField.text = settings.playbackURL
    }

    @IBAction private func cancelTapped(_ sender: UIBarButtonItem) {
        dismiss(animated: true)
    }

    @IBAction private func saveTapped(_ sender: UIBarButtonItem) {
        let settings = BroadcastSettings(
            ingestURL: ingestField.text ?? "",
            streamKey: keyField.text ?? "",
            playbackURL: playbackField.text ?? "").trimmed

        if let problem = settings.problem {
            showAlert(problem.message)
        } else if BroadcastSettingsStore.save(settings) {
            dismiss(animated: true)
        } else {
            showAlert("串流金鑰存不起來，請再試一次")
        }
    }

    private func showAlert(_ message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "好", style: .cancel))
        present(alert, animated: true)
    }
}
