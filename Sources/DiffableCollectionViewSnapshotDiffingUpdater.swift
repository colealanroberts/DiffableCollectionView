//
//  DiffableCollectionViewSnapshotDiffingUpdater.swift
//  DiffableCollectionView
//
//  Created by Cole Roberts on 3/13/26.
//

import SwiftUI

/// Prepares structural changes and targeted cell updates for the diffable data source.
@MainActor
final class DiffableCollectionViewSnapshotDiffingUpdater<Section: Hashable, ID: Hashable> {

    // MARK: - Private Properties

    /// Orders snapshot preparation and application for this collection view.
    private let snapshotQueue: DiffableCollectionViewSnapshotQueue<Section, ID>

    /// The dispatch queue used to prepare the next snapshot and its optional change report.
    private let updateQueue: DispatchQueue

    /// The most recently queued cell-update identifier, used to consume the binding once.
    private var lastCellUpdateToken: UUID?

    /// The preceding cell-update event reported to the pre-apply observer.
    private var previousEvent: DiffableCollectionViewUpdate<ID>.Event?

    // MARK: - Init

    init(
        snapshotQueue: DiffableCollectionViewSnapshotQueue<Section, ID>,
        snapshotScheduler: DiffableCollectionViewSnapshotScheduler
    ) {
        self.snapshotQueue = snapshotQueue
        self.updateQueue = snapshotScheduler.materialize()
    }

    // MARK: - Snapshot Updates

    /// Queues the ordered sections and any pending cell update.
    func applySections(
        _ sections: [DiffableCollectionViewSection<Section, ID>],
        updater: Binding<DiffableCollectionViewUpdate<ID>?>,
        animatingDifferences: Bool,
        onWillPerformUpdates: ((DiffableCollectionViewStateObserver<ID>.UpdateRequest) -> Void)?,
        onDidApplySnapshot: ((DiffableCollectionViewSnapshotChanges<Section, ID>) -> Void)?,
        onSnapshotPrepared: @escaping @MainActor () -> Void
    ) {
        let update = updater.wrappedValue
        let request = update?.uuid == lastCellUpdateToken ? nil : update

        if let request {
            let token = request.uuid
            lastCellUpdateToken = token

            DispatchQueue.main.async {
                if updater.wrappedValue?.uuid == token {
                    updater.wrappedValue = nil
                }
            }
        }

        snapshotQueue.enqueue(animatingDifferences: request?.animated ?? animatingDifferences) { [weak self, updateQueue] current, finish in
            updateQueue.async {
                let proposed = Self.makeSnapshot(
                    sections: sections,
                    cellUpdate: request,
                    current: current
                )
                let onApplied: (() -> Void)?
                if let proposed, let onDidApplySnapshot {
                    let changes = DiffableCollectionViewSnapshotChanges(
                        previous: current,
                        current: proposed.snapshot,
                        hasStructuralChanges: proposed.hasStructuralChanges
                    )
                    onApplied = { onDidApplySnapshot(changes) }
                } else {
                    onApplied = nil
                }

                DispatchQueue.main.async { [weak self] in
                    if let self, let request, proposed != nil {
                        let events = (previous: previousEvent, proposed: request.event)
                        previousEvent = request.event
                        onWillPerformUpdates?(events)
                    }
                    onSnapshotPrepared()
                    finish(proposed?.snapshot, onApplied)
                }
            }
        }
    }

    // MARK: - Snapshot Preparation

    /// Uses the current snapshot for cell-only updates and rebuilds it when the structure changes.
    private nonisolated static func makeSnapshot(
        sections: [DiffableCollectionViewSection<Section, ID>],
        cellUpdate: DiffableCollectionViewUpdate<ID>?,
        current: Snapshot<Section, ID>
    ) -> (snapshot: Snapshot<Section, ID>, hasStructuralChanges: Bool)? {
        let sectionIdentifiers = sections.map(\.section)
        let hasStructuralChanges = current.sectionIdentifiers != sectionIdentifiers || sections.contains {
            current.itemIdentifiers(inSection: $0.section) != $0.items
        }
        guard hasStructuralChanges || cellUpdate != nil else { return nil }

        let requestedIDs: Set<ID>
        let shouldReload: Bool

        switch cellUpdate?.event {
        case .reload(let ids):
            requestedIDs = Set(ids)
            shouldReload = true
        case .reconfigure(let ids):
            requestedIDs = Set(ids)
            shouldReload = false
        case nil:
            requestedIDs = []
            shouldReload = false
        }

        if !hasStructuralChanges {
            let existingIDs = requestedIDs.filter { current.indexOfItem($0) != nil }
            guard !existingIDs.isEmpty else { return nil }

            var snapshot = current
            if shouldReload {
                snapshot.reloadItems(Array(existingIDs))
            } else {
                snapshot.reconfigureItems(Array(existingIDs))
            }
            return (snapshot, false)
        }

        var snapshot = Snapshot<Section, ID>()
        snapshot.appendSections(sectionIdentifiers)

        var itemsToReload: [ID] = []
        var itemsToReconfigure: [ID] = []

        #if DEBUG
        var seenItems = Set<ID>()
        #endif
        for section in sections {
            // The cell builder receives the section, so cross-section moves can change cell content.
            for item in section.items {
                #if DEBUG
                assert(seenItems.insert(item).inserted, "Item identifiers must be unique across all sections.")
                #endif
                guard let oldSection = current.sectionIdentifier(containingItem: item) else { continue }
                let requested = requestedIDs.contains(item)
                if requested, shouldReload {
                    itemsToReload.append(item)
                } else if requested || oldSection != section.section {
                    itemsToReconfigure.append(item)
                }
            }

            snapshot.appendItems(section.items, toSection: section.section)
        }

        snapshot.reloadItems(itemsToReload)
        snapshot.reconfigureItems(itemsToReconfigure)

        return (snapshot, true)
    }
}
