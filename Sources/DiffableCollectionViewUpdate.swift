//
//  DiffableCollectionViewUpdate.swift
//  DiffableCollectionView
//
//  Created by Cole Roberts on 4/4/25.
//

import Foundation

/// A one-shot request to update existing cells by item identifier.
/// - Note: Using `reconfigure` instead of `reload` can help improve performance by avoiding unnecessary content flashes.
/// - Parameter ID: The unique identifier type for the items being updated.
public struct DiffableCollectionViewUpdate<ID: Hashable>: Hashable {
    /// A unique identifier for the event.
    let uuid = UUID()

    /// The type of update.
    let event: Event

    /// Whether the update is animated.
    let animated: Bool

    /// Reconfigures the cells for the supplied identifiers.
    /// - Parameter ids: The identifiers of the items to reconfigure.
    public static func reconfigure<C: Collection<ID>>(ids: C, animated: Bool = true) -> Self {
        .init(event: .reconfigure(ids: Array(ids)), animated: animated)
    }

    /// Reloads the cells for the supplied identifiers.
    /// - Parameter ids: The identifiers of the items to reload.
    public static func reload<C: Collection<ID>>(ids: C, animated: Bool = true) -> Self {
        .init(event: .reload(ids: Array(ids)), animated: animated)
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(uuid)
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.uuid == rhs.uuid
    }
}

// MARK: - DiffableCollectionViewUpdate+Util

extension DiffableCollectionViewUpdate {
    /// Reconfigures the cell with the supplied identifier.
    public static func reconfigure(id: ID, animated: Bool = true) -> Self {
        reconfigure(ids: CollectionOfOne(id), animated: animated)
    }

    /// Reloads the cell with the supplied identifier.
    public static func reload(id: ID, animated: Bool = true) -> Self {
        reload(ids: CollectionOfOne(id), animated: animated)
    }
}

// MARK: - DiffableCollectionViewUpdate+Event

extension DiffableCollectionViewUpdate {
    /// The type of cell update.
    public enum Event {
        /// Refreshes the selected cells in place.
        case reconfigure(ids: [ID])
        /// Reloads the selected cells.
        case reload(ids: [ID])
    }
}

// MARK: - DiffableCollectionViewUpdate+Sendable

extension DiffableCollectionViewUpdate: Sendable where ID: Sendable {}
extension DiffableCollectionViewUpdate.Event: Sendable where ID: Sendable {}
