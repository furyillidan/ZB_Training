import UIKit

// 📘 Compositional Layout（iOS 13+）：用 item → group → section 描述排版。
//    ≈ 舊版的 UICollectionViewFlowLayout，但不用再拿 kScreenW 自己算每格多寬。
extension NSCollectionLayoutSection {
    /// 兩欄的直播間格子
    static func roomGrid() -> NSCollectionLayoutSection {
        let item = NSCollectionLayoutItem(layoutSize: .init(
            widthDimension: .fractionalWidth(1), heightDimension: .estimated(150)))
        let group = NSCollectionLayoutGroup.horizontal(
            layoutSize: .init(widthDimension: .fractionalWidth(1), heightDimension: .estimated(150)),
            repeatingSubitem: item, count: 2)
        group.interItemSpacing = .fixed(12)

        let section = NSCollectionLayoutSection(group: group)
        section.interGroupSpacing = 16
        section.contentInsets = .init(top: 12, leading: 16, bottom: 20, trailing: 16)
        return section
    }
}
