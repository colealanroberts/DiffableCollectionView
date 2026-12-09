//
//  DiffableCollectionViewStateObserver.swift
//  DiffableCollectionView
//
//  Created by Cole Roberts on 4/4/25.
//

import UIKit

/// A state observer for monitoring user interactions within a collection view.
/// `StateObserver` provides closures to track scrolling events and item selections,
/// allowing external components to respond accordingly.
public struct DiffableCollectionViewStateObserver<ID: Hashable> {
    public typealias UpdateRequest = (
        previous: DiffableCollectionViewUpdate<ID>.Event?,
        proposed: DiffableCollectionViewUpdate<ID>.Event
    )

    /// Informs the caller that the collection view was scrolled.
    public var onDidScroll: (() -> Void)?

    /// Reports the geometry of the collection view as it scrolls.
    public var onDidScrollCollectionView: ((DiffableCollectionViewViewport) -> Void)?

    /// Reports when a drag, deceleration, or animated programmatic scroll finishes.
    public var onDidEndScrolling: ((DiffableCollectionViewViewport) -> Void)?

    /// Reports after the backing collection view lays out its content.
    public var onDidLayout: ((DiffableCollectionViewViewport) -> Void)?

    /// Provides the backing view once when SwiftUI creates it, before layout.
    /// Use a weak reference when keeping it for imperative scrolling or layout queries.
    public var onCollectionViewCreated: (@MainActor (UICollectionView) -> Void)?

    /// Informs the caller which `IndexPath` was selected.
    public var onDidSelectIndexPath: ((IndexPath) -> Void)?

    /// Reports the previous and proposed cell-update events before applying the new snapshot.
    public var onWillPerformUpdates: ((UpdateRequest) -> Void)?

    public init(
        onDidScroll: (() -> Void)? = nil,
        onDidSelectIndexPath: ((IndexPath) -> Void)? = nil,
        onWillPerformUpdates: ((UpdateRequest) -> Void)? = nil,
        onDidScrollCollectionView: ((DiffableCollectionViewViewport) -> Void)? = nil
    ) {
        self.onDidScroll = onDidScroll
        self.onDidSelectIndexPath = onDidSelectIndexPath
        self.onWillPerformUpdates = onWillPerformUpdates
        self.onDidScrollCollectionView = onDidScrollCollectionView
    }
}
