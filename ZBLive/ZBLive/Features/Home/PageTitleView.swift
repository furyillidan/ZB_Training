import UIKit

/// 首頁上方「推薦｜遊戲｜娛樂｜趣玩」，選到的字下面有一條線。
final class PageTitleView: UIView {
    var onSelect: ((Int) -> Void)?

    private let stack = UIStackView()
    private let underline = UIView()
    private var buttons: [UIButton] = []
    private var underlineCenter: NSLayoutConstraint?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setUp()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setUp()
    }

    func setTitles(_ titles: [String]) {
        buttons.forEach { $0.removeFromSuperview() }
        buttons = titles.enumerated().map { index, title in
            // 📘 UIAction（iOS 14+）：按鈕直接接 closure，不用 addTarget + #selector
            let button = UIButton(type: .system, primaryAction: UIAction(title: title) { [weak self] _ in
                self?.onSelect?(index)
            })
            button.titleLabel?.adjustsFontForContentSizeCategory = true
            stack.addArrangedSubview(button)
            return button
        }
        select(0, animated: false)
    }

    func select(_ index: Int, animated: Bool) {
        guard buttons.indices.contains(index) else { return }
        for (position, button) in buttons.enumerated() {
            let isSelected = position == index
            button.tintColor = isSelected ? .tintColor : .secondaryLabel
            button.titleLabel?.font = .preferredFont(forTextStyle: isSelected ? .headline : .body)
            button.accessibilityTraits = isSelected ? [.button, .selected] : .button
        }

        // 線的位置跟著按鈕走，不用自己算 x
        underlineCenter?.isActive = false
        underlineCenter = underline.centerXAnchor.constraint(equalTo: buttons[index].centerXAnchor)
        underlineCenter?.isActive = true
        if animated {
            UIView.animate(withDuration: 0.25) { self.layoutIfNeeded() }
        }
    }

    private func setUp() {
        stack.distribution = .fillEqually
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        underline.backgroundColor = .tintColor
        underline.layer.cornerRadius = 1.5
        underline.translatesAutoresizingMaskIntoConstraints = false
        addSubview(underline)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            underline.bottomAnchor.constraint(equalTo: bottomAnchor),
            underline.widthAnchor.constraint(equalToConstant: 28),
            underline.heightAnchor.constraint(equalToConstant: 3),
        ])
    }
}
