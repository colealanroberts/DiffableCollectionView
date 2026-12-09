//
//  CollectionViewUpdateTests.swift
//  DiffableCollectionView
//

import SwiftUI
import XCTest
@testable import DiffableCollectionView

final class CollectionViewUpdateTests: XCTestCase {

    // MARK: - Tests

    @MainActor
    func testBackToBackSectionChangesUseTheLatestSnapshot() async throws {
        let adapter = makeAdapter()
        adapter.applySections([.section("list", items: [1, 3])], animatingDifferences: false)
        adapter.applySections([.section("list", items: [1, 2, 3])], animatingDifferences: false)
        adapter.applySections([.section("list", items: [2, 3, 4])], animatingDifferences: false)

        let dataSource = try dataSource(for: adapter)
        try await waitUntil { dataSource.snapshot().itemIdentifiers == [2, 3, 4] }
    }

    @MainActor
    func testQueuedSnapshotsUseTheirSubmittedCellBuilders() async throws {
        let properties = DiffableCollectionViewProperties<String, Int>(snapshotScheduler: .background)
        var firstBuilderIDs: [Int] = []
        let adapter = DiffableCollectionViewAdapter(properties: properties) { _, id in
            firstBuilderIDs.append(id)
            return Text("First")
        }
        let window = show(adapter.collectionView)
        defer { window.isHidden = true }

        adapter.applySections([.section("list", items: [1])], animatingDifferences: false)

        var secondBuilderIDs: [Int] = []
        adapter.updateConfiguration(properties: properties) { _, id in
            secondBuilderIDs.append(id)
            return Text("Second")
        }
        adapter.applySections([.section("list", items: [2])], animatingDifferences: false)

        try await waitUntil {
            adapter.collectionView.layoutIfNeeded()
            return secondBuilderIDs.contains(2)
        }
        XCTAssertEqual(Set(firstBuilderIDs), [1])
        XCTAssertEqual(Set(secondBuilderIDs), [2])
    }

    @MainActor
    func testReconfiguringAnExistingCellUsesTheLatestBuilder() async throws {
        let adapter = makeAdapter()
        let window = show(adapter.collectionView)
        defer { window.isHidden = true }

        let sections: [DiffableCollectionViewSection<String, Int>] = [.section("list", items: [1])]
        var update: DiffableCollectionViewUpdate<Int>?
        let binding = Binding(get: { update }, set: { update = $0 })
        adapter.applySections(sections, updater: binding, animatingDifferences: false)

        let indexPath = IndexPath(item: 0, section: 0)
        try await waitUntil {
            adapter.collectionView.layoutIfNeeded()
            return adapter.collectionView.cellForItem(at: indexPath) != nil
        }
        let originalCell = try XCTUnwrap(adapter.collectionView.cellForItem(at: indexPath))

        var builtTitle: String?
        adapter.updateConfiguration(properties: .init()) { _, _ in
            let title = "Edited title"
            builtTitle = title
            return Text(title)
        }
        update = .reconfigure(id: 1, animated: false)
        adapter.applySections(sections, updater: binding, animatingDifferences: false)
        try await waitUntil { builtTitle == "Edited title" }
        XCTAssertTrue(adapter.collectionView.cellForItem(at: indexPath) === originalCell)
    }

    @MainActor
    func testReorderedSectionsKeepTheirLayouts() async throws {
        let adapter = makeAdapter(properties: .init(
            layoutBuilder: { section in
                .vertical(verticalSize: .absolute(section == "short" ? 40 : 90))
            },
            snapshotScheduler: .background
        ))
        let window = show(adapter.collectionView)
        defer { window.isHidden = true }

        let short = DiffableCollectionViewSection(section: "short", items: [1])
        let tall = DiffableCollectionViewSection(section: "tall", items: [2])
        adapter.applySections([short, tall], animatingDifferences: false)

        func heightsMatch(_ heights: [CGFloat]) -> Bool {
            adapter.collectionView.layoutIfNeeded()
            return heights.enumerated().allSatisfy { section, height in
                let indexPath = IndexPath(item: 0, section: section)
                return adapter.collectionView.layoutAttributesForItem(at: indexPath)?.size.height == height
            }
        }

        try await waitUntil { heightsMatch([40, 90]) }
        adapter.applySections([tall, short], animatingDifferences: true)
        try await waitUntil { heightsMatch([90, 40]) }
    }

    @MainActor
    func testOrderedSectionsConsumeCellUpdatesOnce() async throws {
        let adapter = makeAdapter()
        let window = show(adapter.collectionView)
        defer { window.isHidden = true }

        let sections: [DiffableCollectionViewSection<String, Int>] = [.section("list", items: [1, 2])]
        var update: DiffableCollectionViewUpdate<Int>?
        let binding = Binding(get: { update }, set: { update = $0 })
        var buildCounts: [Int: Int] = [:]
        var observedEvents = 0
        let properties = DiffableCollectionViewProperties<String, Int>(
            stateObserver: .init(onWillPerformUpdates: { _ in observedEvents += 1 })
        )
        adapter.updateConfiguration(properties: properties) { _, id in
            buildCounts[id, default: 0] += 1
            return Text("Item \(id)")
        }

        func apply() {
            adapter.applySections(sections, updater: binding, animatingDifferences: false)
        }

        apply()
        let indexPath = IndexPath(item: 0, section: 0)
        let neighborIndexPath = IndexPath(item: 1, section: 0)
        try await waitUntil {
            adapter.collectionView.layoutIfNeeded()
            return adapter.collectionView.cellForItem(at: indexPath) != nil
                && adapter.collectionView.cellForItem(at: neighborIndexPath) != nil
        }
        let firstBuildCount = buildCounts[1, default: 0]
        let secondBuildCount = buildCounts[2, default: 0]
        let originalCell = try XCTUnwrap(adapter.collectionView.cellForItem(at: indexPath))

        update = .reconfigure(ids: [1, 1, 99][...], animated: false)
        apply()
        apply()
        try await waitUntil { update == nil && buildCounts[1, default: 0] > firstBuildCount }
        XCTAssertTrue(adapter.collectionView.cellForItem(at: indexPath) === originalCell)

        update = .reload(id: 2, animated: false)
        XCTAssertEqual(update?.animated, false)
        apply()
        try await waitUntil { update == nil && buildCounts[2, default: 0] > secondBuildCount }
        XCTAssertEqual(buildCounts[1], firstBuildCount + 1)
        XCTAssertEqual(buildCounts[2], secondBuildCount + 1)
        XCTAssertEqual(observedEvents, 2)
    }

    @MainActor
    func testAppliedSnapshotReportsCommittedChanges() async throws {
        let adapter = makeAdapter()
        let dataSource = try dataSource(for: adapter)
        var reports: [DiffableCollectionViewSnapshotChanges<String, Int>] = []
        var appliedItems: [[Int]] = []
        var properties = DiffableCollectionViewProperties<String, Int>()
        properties.onDidApplySnapshot = { report in
            reports.append(report)
            appliedItems.append(dataSource.snapshot().itemIdentifiers)
        }
        adapter.updateConfiguration(properties: properties) { _, id in Text("Item \(id)") }

        adapter.applySections([
            .section("first", items: [1, 2, 3]),
            .section("second", items: [4]),
            .section("old", items: [5])
        ], animatingDifferences: false)

        let sections: [DiffableCollectionViewSection<String, Int>] = [
            .section("second", items: [4, 3]),
            .section("first", items: [2, 1]),
            .section("new", items: [6])
        ]
        var update: DiffableCollectionViewUpdate<Int>? = .reload(ids: [2, 5, 6, 99], animated: false)
        let binding = Binding(get: { update }, set: { update = $0 })
        adapter.applySections(sections, updater: binding, animatingDifferences: false)
        adapter.applySections(sections, animatingDifferences: false)
        update = .reconfigure(id: 99, animated: false)
        adapter.applySections(sections, updater: binding, animatingDifferences: false)
        update = .reconfigure(id: 4, animated: false)
        adapter.applySections(sections, updater: binding, animatingDifferences: false)

        try await waitUntil { appliedItems.count >= 3 }
        XCTAssertEqual(appliedItems, [[1, 2, 3, 4, 5], [4, 3, 2, 1, 6], [4, 3, 2, 1, 6]])
        let changes = try XCTUnwrap(reports.dropFirst().first)
        XCTAssertEqual(changes.insertedSections, ["new"])
        XCTAssertEqual(changes.removedSections, ["old"])
        XCTAssertEqual(changes.sectionOrder?.current, ["second", "first", "new"])
        XCTAssertEqual(changes.insertedItems, [6])
        XCTAssertEqual(changes.removedItems, [5])
        XCTAssertEqual(changes.movedItems.map(\.id), [3])
        XCTAssertEqual(changes.movedItems.first?.fromSection, "first")
        XCTAssertEqual(changes.movedItems.first?.toSection, "second")
        XCTAssertEqual(changes.itemOrder.first?.current, [2, 1])
        XCTAssertEqual(changes.reloadedItems, [2])
        XCTAssertEqual(changes.reconfiguredItems, [3])
        XCTAssertEqual(reports.last?.reconfiguredItems, [4])
        XCTAssertEqual(reports.last?.reloadedItems, [])
        XCTAssertTrue(changes.debugDescription.contains("  Moved items (1)\n    - 3: \"first\" → \"second\""))
        XCTAssertTrue(changes.debugDescription.contains("  Reloaded items (1)\n    - 2"))
        XCTAssertTrue(changes.debugDescription.contains("    Before (2)\n      - 1\n      - 2"))
    }

    // MARK: - Test Helpers

    @MainActor
    private func makeAdapter(
        properties: DiffableCollectionViewProperties<String, Int> = .init()
    ) -> DiffableCollectionViewAdapter<String, Int, Text> {
        DiffableCollectionViewAdapter(properties: properties) { _, item in Text("Item \(item)") }
    }

    @MainActor
    private func dataSource(
        for adapter: DiffableCollectionViewAdapter<String, Int, Text>
    ) throws -> DataSource<String, Int> {
        try XCTUnwrap(adapter.collectionView.dataSource as? DataSource<String, Int>)
    }

    @MainActor
    private func show(_ collectionView: UICollectionView) -> UIWindow {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        let controller = UIViewController()
        controller.view.addSubview(collectionView)
        collectionView.frame = window.bounds
        window.rootViewController = controller
        window.isHidden = false
        window.layoutIfNeeded()
        return window
    }

    @MainActor
    private func waitUntil(
        _ condition: () -> Bool,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        for _ in 0..<200 {
            if condition() { return }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("Collection view did not reach the expected state", file: file, line: line)
    }
}
