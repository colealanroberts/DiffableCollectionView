//
//  DiffableCollectionViewProperties.swift
//  DiffableCollectionView
//
//  Created by Cole Roberts on 4/4/25.
//

import UIKit

public struct DiffableCollectionViewProperties<Section: Hashable, ID: Hashable> {

    // MARK: - Public Properties

    /// Enables configuration of the backing compositional layout through closure-backed syntax.
    public var layoutBuilder: (Section) -> DiffableCollectionViewLayout

    /// Change this value when the section layout changes independently of the items.
    public var layoutRevision: AnyHashable?

    /// The primary scrolling axis of the compositional layout.
    /// - Note: The default value is `.vertical`.
    public var scrollDirection: UICollectionView.ScrollDirection = .vertical

    /// Whether scrolling settles at a viewport boundary.
    /// - Note: The default value is `true`.
    public var isPagingEnabled = false

    /// Whether *horizontal *scroll indicators are displayed in the collection view.
    /// - Note: The default value is `true`.
    public var showsHorizontalScrollIndicator = true

    /// Whether *vertical *scroll indicators are displayed in the collection view.
    /// - Note: The default value is `true`.
    public var showsVerticalScrollIndicator = true

    /// Chooses the queue used to prepare snapshots. Snapshots are applied on the main actor.
    /// The collection view reads this setting on its first snapshot submission and reuses
    /// the resulting queue for the lifetime of its coordinator.
    /// Use thread-safe identifiers when choosing a background queue.
    public var snapshotScheduler: DiffableCollectionViewSnapshotScheduler

    /// The default animation preference when applying a snapshot.
    /// A cell update can supply its own animation preference.
    public var animatesDifferences: Bool

    /// The collection view's background color. A nil value uses the UIKit default.
    public var backgroundColor: UIColor?

    /// Yields scroll information through a series of closure-backed properties.
    public var stateObserver: DiffableCollectionViewStateObserver<ID>

    /// Reports changes after UIKit finishes applying a snapshot. No-op updates are skipped.
    public var onDidApplySnapshot: ((DiffableCollectionViewSnapshotChanges<Section, ID>) -> Void)?

    // MARK: - Init

    public init(
        layoutBuilder: @escaping (Section) -> DiffableCollectionViewLayout = { _ in .list() },
        snapshotScheduler: DiffableCollectionViewSnapshotScheduler = .main,
        animatesDifferences: Bool = true,
        stateObserver: DiffableCollectionViewStateObserver<ID> = DiffableCollectionViewStateObserver(),
        backgroundColor: UIColor? = nil,
        layoutRevision: AnyHashable? = nil
    ) {
        self.layoutBuilder = layoutBuilder
        self.snapshotScheduler = snapshotScheduler
        self.animatesDifferences = animatesDifferences
        self.stateObserver = stateObserver
        self.backgroundColor = backgroundColor
        self.layoutRevision = layoutRevision
    }
}
