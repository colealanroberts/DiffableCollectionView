//
//  DiffableCollectionViewAdapter.swift
//  DiffableCollectionView
//
//  Created by Cole Roberts on 4/4/25.
//

import SwiftUI

typealias Snapshot = NSDiffableDataSourceSnapshot
typealias DataSource = UICollectionViewDiffableDataSource
typealias CellRegistration = UICollectionView.CellRegistration

public final class DiffableCollectionViewAdapter<Section: Hashable, ID: Hashable, Cell: View>: NSObject, UICollectionViewDelegate {

    // MARK: - Public Properties

    let collectionView: UICollectionView

    // MARK: - Private Properties

    private var cellBuilder: (Section, ID) -> Cell
    private var pendingCellBuilder: (Section, ID) -> Cell
    private var properties: DiffableCollectionViewProperties<Section, ID>
    private let layoutProvider: DiffableCollectionViewLayoutProvider<Section, ID>
    private let defaultBackgroundColor: UIColor?
    private lazy var dataSource = Self.makeDataSource(for: collectionView) { [weak self] section, id in
        self?.cellBuilder(section, id)
    }
    private lazy var snapshotQueue = DiffableCollectionViewSnapshotQueue(dataSource: dataSource)
    private lazy var diffingSnapshotUpdater = DiffableCollectionViewSnapshotDiffingUpdater(
        snapshotQueue: snapshotQueue,
        snapshotScheduler: properties.snapshotScheduler
    )

    // MARK: - Init

    init(
        properties: DiffableCollectionViewProperties<Section, ID>,
        cellBuilder: @escaping (Section, ID) -> Cell
    ) {
        self.properties = properties
        self.cellBuilder = cellBuilder
        self.pendingCellBuilder = cellBuilder
        let layoutProvider = DiffableCollectionViewLayoutProvider(properties: properties)
        self.layoutProvider = layoutProvider

        let collectionView = Self.makeCollectionView(
            using: layoutProvider.makeLayout(scrollDirection: properties.scrollDirection)
        )
        self.collectionView = collectionView
        self.defaultBackgroundColor = collectionView.backgroundColor
        collectionView.backgroundColor = properties.backgroundColor ?? defaultBackgroundColor
        collectionView.isPagingEnabled = properties.isPagingEnabled
        collectionView.isDirectionalLockEnabled = properties.isPagingEnabled
        collectionView.showsHorizontalScrollIndicator = properties.showsHorizontalScrollIndicator
        collectionView.showsVerticalScrollIndicator = properties.showsVerticalScrollIndicator

        super.init()
        layoutProvider.dataSource = dataSource
        collectionView.delegate = self
        collectionView.onLayout = { [weak self] collectionView in
            let viewport = DiffableCollectionViewViewport(collectionView: collectionView)
            self?.properties.stateObserver.onDidLayout?(viewport)
        }
    }

    func updateConfiguration(
        properties: DiffableCollectionViewProperties<Section, ID>,
        cellBuilder: @escaping (Section, ID) -> Cell
    ) {
        let layoutChanged = self.properties.layoutRevision != properties.layoutRevision
        let directionChanged = self.properties.scrollDirection != properties.scrollDirection
        self.properties = properties
        self.pendingCellBuilder = cellBuilder
        layoutProvider.layoutBuilder = properties.layoutBuilder
        let backgroundColor = properties.backgroundColor ?? defaultBackgroundColor
        if collectionView.backgroundColor != backgroundColor {
            collectionView.backgroundColor = backgroundColor
        }
        if collectionView.isPagingEnabled != properties.isPagingEnabled {
            collectionView.isPagingEnabled = properties.isPagingEnabled
            collectionView.isDirectionalLockEnabled = properties.isPagingEnabled
        }
        if directionChanged,
           let layout = collectionView.collectionViewLayout as? UICollectionViewCompositionalLayout {
            let configuration = layout.configuration
            configuration.scrollDirection = properties.scrollDirection
            layout.configuration = configuration
        }
        if layoutChanged {
            collectionView.collectionViewLayout.invalidateLayout()
        }
    }

    // MARK: - Snapshot Updates

    func applySections(
        _ sections: [DiffableCollectionViewSection<Section, ID>],
        updater: Binding<DiffableCollectionViewUpdate<ID>?> = .constant(nil),
        animatingDifferences: Bool
    ) {
        diffingSnapshotUpdater.applySections(
            sections,
            updater: updater,
            animatingDifferences: animatingDifferences,
            onWillPerformUpdates: properties.stateObserver.onWillPerformUpdates,
            onDidApplySnapshot: properties.onDidApplySnapshot,
            onSnapshotPrepared: { [weak self, pendingCellBuilder] in
                // Activate the builder submitted with this snapshot, even if only the builder changed.
                self?.cellBuilder = pendingCellBuilder
            }
        )
    }

    // MARK: - UIScrollViewDelegate

    public func scrollViewDidScroll(_ scrollView: UIScrollView) {
        properties.stateObserver.onDidScroll?()
        let viewport = DiffableCollectionViewViewport(collectionView: collectionView)
        properties.stateObserver.onDidScrollCollectionView?(viewport)
    }

    public func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate {
            let viewport = DiffableCollectionViewViewport(collectionView: collectionView)
            properties.stateObserver.onDidEndScrolling?(viewport)
        }
    }

    public func scrollViewDidEndDecelerating(_ scrolView: UIScrollView) {
        let viewport = DiffableCollectionViewViewport(collectionView: collectionView)
        properties.stateObserver.onDidEndScrolling?(viewport)
    }

    public func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
        let viewport = DiffableCollectionViewViewport(collectionView: collectionView)
        properties.stateObserver.onDidEndScrolling?(viewport)
    }

    // MARK: - UICollectionViewDelegate

    public func collectionView(
        _ collectionView: UICollectionView,
        didSelectItemAt indexPath: IndexPath
    ) {
        properties.stateObserver.onDidSelectIndexPath?(indexPath)
    }
}
