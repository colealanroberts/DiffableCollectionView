//
//  DiffableCollectionView.swift
//  DiffableCollectionView
//
//  Created by Cole Roberts on 4/4/25.
//

import SwiftUI
import UIKit

/// A SwiftUI wrapper for `UICollectionView`, allowing the use of a declarative API to manage and display collection-based content with custom cells, powered by SwiftUI with the performance of UIKit.
///
/// `CollectionView` is a generic `UIViewRepresentable` that supports dynamic content updates and
/// customization through properties and a cell-building closures.
///
/// - Parameters:
///   - Section: The type representing sections in the collection view. Must conform to `Hashable`.
///   - ID: The type representing unique identifiers for each item. Must conform to `Hashable`.
///   - V: The SwiftUI `View` used as a cell representation.
///
/// ## Example Usage:
/// ```swift
/// ```
///
public struct DiffableCollectionView<Section: Hashable, ID: Hashable, Cell: View>: UIViewRepresentable {

    // MARK: - Private Properties

    @Environment(\.isScrollEnabled) private var isScrollEnabled
    @Binding private var updater: DiffableCollectionViewUpdate<ID>?

    private let sections: [DiffableCollectionViewSection<Section, ID>]
    private let properties: DiffableCollectionViewProperties<Section, ID>
    private let cellBuilder: (Section, ID) -> Cell

    // MARK: - Init

    /// A diffing-based initializer.
    ///
    /// Pass the full set of `sections` each update; the underlying diffable data source
    /// computes changes and animates differences. Section identifiers must be unique, and
    /// item identifiers must be unique across all sections.
    /// Pass a binding in `updater` to reload or reconfigure retained items once.
    /// The binding is cleared after the request is queued.
    public init(
        sections: [DiffableCollectionViewSection<Section, ID>],
        updater: Binding<DiffableCollectionViewUpdate<ID>?> = .constant(nil),
        @ViewBuilder cellBuilder: @escaping (_ section: Section, _ item: ID) -> Cell,
        configure: (inout DiffableCollectionViewProperties<Section, ID>) -> Void = { _ in }
    ) {
        var properties = DiffableCollectionViewProperties<Section, ID>()
        configure(&properties)
        self.properties = properties
        self._updater = updater
        self.sections = sections
        self.cellBuilder = cellBuilder
    }

    /// Convenience for the common single-section case where items are being added or removed.
    public init(
        section: Section,
        items: [ID],
        updater: Binding<DiffableCollectionViewUpdate<ID>?> = .constant(nil),
        @ViewBuilder cellBuilder: @escaping (_ section: Section, _ item: ID) -> Cell,
        configure: (inout DiffableCollectionViewProperties<Section, ID>) -> Void = { _ in }
    ) {
        self.init(
            sections: [.init(section: section, items: items)],
            updater: updater,
            cellBuilder: cellBuilder,
            configure: configure
        )
    }

    /// Convenience for a single section keyed by `0`.
    public init(
        items: [ID],
        updater: Binding<DiffableCollectionViewUpdate<ID>?> = .constant(nil),
        @ViewBuilder cellBuilder: @escaping (_ section: Section, _ item: ID) -> Cell,
        configure: (inout DiffableCollectionViewProperties<Section, ID>) -> Void = { _ in }
    ) where Section == Int {
        self.init(
            section: 0,
            items: items,
            updater: updater,
            cellBuilder: cellBuilder,
            configure: configure
        )
    }

    // MARK: - Public Methods

    public func makeCoordinator() -> DiffableCollectionViewAdapter<Section, ID, Cell> {
        DiffableCollectionViewAdapter<Section, ID, Cell>(
            properties: properties,
            cellBuilder: cellBuilder
        )
    }

    public func makeUIView(context: Context) -> UICollectionView {
        let collectionView = context.coordinator.collectionView
        collectionView.isScrollEnabled = isScrollEnabled
        properties.stateObserver.onCollectionViewCreated?(collectionView)
        return collectionView
    }

    public func updateUIView(_ uiView: UICollectionView, context: Context) {
        if uiView.isScrollEnabled != isScrollEnabled {
            uiView.isScrollEnabled = isScrollEnabled
        }

        context.coordinator.updateConfiguration(
            properties: properties,
            cellBuilder: cellBuilder
        )

        context.coordinator.applySections(
            sections,
            updater: $updater,
            animatingDifferences: properties.animatesDifferences
        )
    }
}
