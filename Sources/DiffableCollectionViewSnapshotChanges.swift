//
//  DiffableCollectionViewSnapshotChanges.swift
//  DiffableCollectionView
//
//  Created by Cole Roberts on 4/4/25.
//

import Foundation
import UIKit

/// The changes between the previous and current collection view snapshots.
///
/// The `onDidApplySnapshot` callback delivers these changes after UIKit applies the current snapshot.
/// Use `debugPrint(_:)` to log a summary of the changes.
///
/// - Parameters:
///   - Section: The section identifier type.
///   - ID: The item identifier type.
public struct DiffableCollectionViewSnapshotChanges<Section: Hashable, ID: Hashable>: CustomDebugStringConvertible {

    // MARK: - Public Properties

    /// Sections added by the update, in current snapshot order.
    public let insertedSections: [Section]

    /// Sections removed by the update, in previous snapshot order.
    public let removedSections: [Section]

    /// The full section order before and after the update.
    /// This is `nil` unless sections present in both snapshots changed relative order.
    public let sectionOrder: (previous: [Section], current: [Section])?

    /// Items added by the update, in current snapshot order.
    public let insertedItems: [ID]

    /// Items removed by the update, in previous snapshot order.
    public let removedItems: [ID]

    /// Items that kept their identifier and moved to another section.
    public let movedItems: [(id: ID, fromSection: Section, toSection: Section)]

    /// Before-and-after order of retained items in each section where their relative order changed.
    public let itemOrder: [(section: Section, previous: [ID], current: [ID])]

    /// Items marked for reload in the applied snapshot.
    public let reloadedItems: [ID]

    /// Items marked for reconfiguration in the applied snapshot.
    public let reconfiguredItems: [ID]

    // MARK: - Init

    /// Compares the current snapshot with the previous one. Cell-only updates skip the order comparison.
    init(
        previous: Snapshot<Section, ID>,
        current: Snapshot<Section, ID>,
        hasStructuralChanges: Bool
    ) {
        self.reloadedItems = current.reloadedItemIdentifiers
        self.reconfiguredItems = current.reconfiguredItemIdentifiers

        guard hasStructuralChanges else {
            self.insertedSections = []
            self.removedSections = []
            self.sectionOrder = nil
            self.insertedItems = []
            self.removedItems = []
            self.movedItems = []
            self.itemOrder = []
            return
        }

        // Compare retained sections separately so insertions and removals do not count as reorders.
        let previousSections = previous.sectionIdentifiers
        let currentSections = current.sectionIdentifiers
        let previousSectionIDs = Set(previousSections)
        let currentSectionIDs = Set(currentSections)
        self.insertedSections = currentSections.filter { !previousSectionIDs.contains($0) }
        self.removedSections = previousSections.filter { !currentSectionIDs.contains($0) }
        let previousRetainedSections = previousSections.filter(currentSectionIDs.contains)
        let currentRetainedSections = currentSections.filter(previousSectionIDs.contains)
        self.sectionOrder = previousRetainedSections == currentRetainedSections ? nil : (previousSections, currentSections)

        // Compare membership across the whole snapshot so cross-section moves keep their identity.
        let previousItems = previous.itemIdentifiers
        let currentItems = current.itemIdentifiers
        let previousItemIDs = Set(previousItems)
        let currentItemIDs = Set(currentItems)
        self.insertedItems = currentItems.filter { !previousItemIDs.contains($0) }
        self.removedItems = previousItems.filter { !currentItemIDs.contains($0) }
        self.movedItems = currentItems.compactMap { id in
            guard let from = previous.sectionIdentifier(containingItem: id),
                  let to = current.sectionIdentifier(containingItem: id),
                  from != to else { return nil }
            return (id, from, to)
        }

        // Compare relative order among items that stayed in the section.
        self.itemOrder = currentRetainedSections.compactMap { section in
            let previousOrder = previous.itemIdentifiers(inSection: section).filter {
                current.sectionIdentifier(containingItem: $0) == section
            }
            let currentOrder = current.itemIdentifiers(inSection: section).filter {
                previous.sectionIdentifier(containingItem: $0) == section
            }
            return previousOrder == currentOrder ? nil : (section, previousOrder, currentOrder)
        }
    }

    // MARK: - CustomDebugStringConvertible

    /// A multiline summary that groups changes by category and lists each identifier on its own line.
    public var debugDescription: String {
        var lines = ["Snapshot changes"]

        func appendList<T>(
            _ label: String,
            _ values: [T],
            indent: String = "  ",
            describe: (T) -> String = { String(reflecting: $0) }
        ) {
            guard !values.isEmpty else { return }
            lines.append("\(indent)\(label) (\(values.count))")
            for value in values {
                lines.append("\(indent)  - \(describe(value))")
            }
        }

        func appendOrder<T>(_ label: String, previous: [T], current: [T]) {
            lines.append("  \(label)")
            appendList("Before", previous, indent: "    ")
            appendList("After", current, indent: "    ")
        }

        appendList("Inserted sections", insertedSections)
        appendList("Removed sections", removedSections)
        if let sectionOrder {
            appendOrder("Section order", previous: sectionOrder.previous, current: sectionOrder.current)
        }
        appendList("Inserted items", insertedItems)
        appendList("Removed items", removedItems)
        appendList("Moved items", movedItems) { move in
            "\(String(reflecting: move.id)): "
                + "\(String(reflecting: move.fromSection)) → \(String(reflecting: move.toSection))"
        }
        for order in itemOrder {
            appendOrder(
                "Item order in \(String(reflecting: order.section))",
                previous: order.previous,
                current: order.current
            )
        }
        appendList("Reloaded items", reloadedItems)
        appendList("Reconfigured items", reconfiguredItems)
        return lines.count == 1 ? "No snapshot changes" : lines.joined(separator: "\n")
    }
}
