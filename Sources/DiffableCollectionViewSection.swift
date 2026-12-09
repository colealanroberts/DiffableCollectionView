//
//  DiffableCollectionViewSection.swift
//  DiffableCollectionView
//
//  Created by Cole Roberts on 3/13/26.
//

import Foundation

/// A value describing a section and the items it contains.
///
/// Section identifiers must be unique within the collection. Item identifiers must be
/// unique across all sections so the diffable data source can track items as they move.
public struct DiffableCollectionViewSection<Section: Hashable, ID: Hashable> {

    // MARK: - Public Properties

    /// The stable identifier of the section.
    public let section: Section

    /// The item identifiers in display order.
    public let items: [ID]

    // MARK: - Init

    /// Creates a section with the supplied identifier and ordered items.
    public init(
        section: Section,
        items: [ID]
    ) {
        self.section = section
        self.items = items
    }
}

// MARK: - DiffableCollectionViewSection+Sendable

extension DiffableCollectionViewSection: Sendable where Section: Sendable, ID: Sendable {}

// MARK: - DiffableCollectionViewSection+Util

public extension DiffableCollectionViewSection {
    /// Creates a section with the supplied identifier and ordered items.
    static func section(
        _ section: Section,
        items: [ID]
    ) -> Self {
        .init(section: section, items: items)
    }
}
