//
//  DiffableCollectionViewSnapshotQueue.swift
//  DiffableCollectionView
//

import UIKit

/// Serializes snapshot reads and applications on the main actor.
@MainActor
final class DiffableCollectionViewSnapshotQueue<Section: Hashable, ID: Hashable> {

    // MARK: - Types

    /// Receives the current snapshot and completes with an optional replacement and apply callback.
    /// A `nil` replacement advances the queue without applying a snapshot.
    typealias PrepareSnapshot = (Snapshot<Section, ID>, @escaping (Snapshot<Section, ID>?, (() -> Void)?) -> Void) -> Void

    // MARK: - Private Properties

    /// The data source whose snapshots are read and applied by this queue.
    private let dataSource: DataSource<Section, ID>

    /// The queued updates in submission order.
    private var pending: [() -> Void] = []

    /// Whether an update is scheduled, being prepared, or being applied.
    private var isProcessing = false

    // MARK: - Init

    init(dataSource: DataSource<Section, ID>) {
        self.dataSource = dataSource
    }

    // MARK: - Snapshot Updates

    /// Queues an update to prepare against the latest applied snapshot.
    func enqueue(
        animatingDifferences: Bool,
        prepare: @escaping PrepareSnapshot
    ) {
        pending.append { [weak self] in
            guard let self else { return }
            prepare(dataSource.snapshot()) { [weak self] snapshot, onApplied in
                guard let self else { return }
                guard let snapshot else {
                    scheduleNext()
                    return
                }

                dataSource.apply(snapshot, animatingDifferences: animatingDifferences) { [weak self] in
                    onApplied?()
                    self?.scheduleNext()
                }
            }
        }

        guard !isProcessing else { return }
        isProcessing = true
        scheduleNext()
    }

    // MARK: - Private Methods

    /// Starts the next update after the current preparation or application finishes.
    private func scheduleNext() {
        guard !pending.isEmpty else {
            isProcessing = false
            return
        }

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let prepare = pending.removeFirst()
            prepare()
        }
    }
}
