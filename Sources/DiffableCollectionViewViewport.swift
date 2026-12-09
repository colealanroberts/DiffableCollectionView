//
//  DiffableCollectionViewViewport.swift
//  DiffableCollectionView
//
//  Created by Cole Roberts on 12/9/26.
//

import UIKit

/// The collection view's geometry at the time of a layout or scroll event.
public struct DiffableCollectionViewViewport: Equatable {

    // MARK: - Properties

    /// The inset after UIKit applies safe-area adjustments.
    public let adjustedContentInset: UIEdgeInsets

    /// The bounds of the view.
    public let bounds: CGRect

    /// The inset of the content in the view.
    public let contentInset: UIEdgeInsets

    /// The offset of the content in the view.
    public let contentOffset: CGPoint

    /// The size of the scrollable content.
    public let contentSize: CGSize

    // MARK: - Init

    /// Captures the collection view's geometry for delivery to an observer.
    @MainActor
    init(
        collectionView: UICollectionView
    ) {
        self.adjustedContentInset = collectionView.adjustedContentInset
        self.bounds = collectionView.bounds
        self.contentInset = collectionView.contentInset
        self.contentOffset = collectionView.contentOffset
        self.contentSize = collectionView.contentSize
    }
}
