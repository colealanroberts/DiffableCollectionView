//
//  DiffableCollectionViewSnapshotScheduler.swift
//  DiffableCollectionView
//
//  Created by Cole Roberts on 4/4/25.
//

import Foundation

/// Determines which dispatch queue prepares full snapshots. All snapshots are applied
/// on the main actor. Use thread-safe section and item identifiers with a custom queue.
///
/// - Cases:
///   - `main`: Executes updates on the main queue (`DispatchQueue.main/MainActor`).
///   - `queue(name:qos:)`: Defines a custom queue with a given name and quality of service (`QoS`).
///
/// - Utilities:
///   - `qos(_:)`: Creates a new `SnapshotScheduler` with a random UUID-based queue name and the specified QoS.
///   - `background`: A predefined scheduler running on a background queue with `.background` QoS.
public enum DiffableCollectionViewSnapshotScheduler {
    /// The main queue, i.e. `DispatchQueue.main/MainActor`.
    case main

    /// A custom queue with an associated name.
    case queue(name: String, qos: DispatchQoS)

    // MARK: - SnapshotScheduler+Util

    public static func qos(_ qos: DispatchQoS) -> Self {
        .queue(name: UUID().uuidString, qos: qos)
    }

    public static var background: Self {
        .queue(name: UUID().uuidString, qos: .background)
    }

    /// Returns the shared main queue or creates a serial queue for the custom configuration.
    func materialize() -> DispatchQueue {
        switch self {
        case .main:
            return .main
        case .queue(let name, let qos):
            return DispatchQueue(label: name, qos: qos)
        }
    }
}
