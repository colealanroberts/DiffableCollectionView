# DiffableCollectionView

DiffableCollectionView brings UIKit’s collection view to SwiftUI. You describe the ordered sections and build each cell as a SwiftUI view. UIKit applies inserts, deletes, and moves through its diffable data source.

Use it when a screen needs layouts that vary by section, collection-view scrolling behavior, or explicit control over which cells refresh.

## Installation

DiffableCollectionView targets **iOS 16 and later** and uses Swift Package Manager with a Swift 5.9 tools manifest.

In Xcode, choose **File → Add Package Dependencies**, enter the repository URL, and add the `DiffableCollectionView` product to your app target.

```text
https://github.com/colealanroberts/DiffableCollectionView
```

## A simple to-do list

Start with to-dos numbered 0 through 5. Each tap on **Add to-do** appends the next number, and UIKit animates the new cell into place.

```swift
import DiffableCollectionView
import SwiftUI

struct TodoList: View {
    @State
    var tasks: [Int] = Array(0...5)

    var body: some View {
        VStack {
            Button("Add to-do") {
                tasks.append(tasks.count)
            }

            DiffableCollectionView(items: tasks) { _, task in
                Text("To-do \(task)")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
        }
    }
}
```

Each number serves as a stable ID in this append-only example. The board below uses UUIDs so editing a task keeps its identity.

## A to-do board with targeted updates

Show today's tasks in a grid and later tasks in a list. Tapping a task changes its completion state and reconfigures that cell by UUID.

```swift
import DiffableCollectionView
import SwiftUI

struct TodoBoard: View {
    enum Bucket: CaseIterable, Hashable {
        case today
        case later
    }

    struct Todo: Identifiable {
        let id = UUID()
        let title: String
        let bucket: Bucket
        var isDone = false
    }

    @State
    var todos: [Todo] = [
        Todo(title: "Send the invoice", bucket: .today),
        Todo(title: "Pick up groceries", bucket: .today),
        Todo(title: "Book the train", bucket: .later)
    ]

    @State
    var updater: DiffableCollectionViewUpdate<UUID>?

    var body: some View {
        let todosByID = Dictionary(uniqueKeysWithValues: todos.map { ($0.id, $0) })
        let sections = Bucket.allCases.map { bucket in
            DiffableCollectionViewSection(
                section: bucket,
                items: todos.filter { $0.bucket == bucket }.map(\.id)
            )
        }

        DiffableCollectionView(sections: sections, updater: $updater) { _, id in
            todoRow(todosByID[id])
        } configure: { properties in
            properties.layoutBuilder = { bucket in
                switch bucket {
                case .today: .grid(columns: 2)
                case .later: .list()
                }
            }
        }
    }

    @ViewBuilder
    private func todoRow(_ todo: Todo?) -> some View {
        if let todo {
            Button {
                toggle(todo.id)
            } label: {
                Label(todo.title, systemImage: todo.isDone ? "checkmark.circle.fill" : "circle")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
            .buttonStyle(.plain)
        }
    }

    private func toggle(_ id: UUID) {
        guard let index = todos.firstIndex(where: { $0.id == id }) else { return }
        todos[index].isDone.toggle()
        updater = .reconfigure(id: id)
    }
}
```

Keep section IDs unique and item IDs unique across the collection. To add, delete, or move tasks, change the ordered sections. For content changes that keep the same ID, use `.reconfigure(id:)` to refresh the existing cell or `.reload(id:)` to request a UIKit reload. Both methods also accept a collection of IDs via `ids:`.

The `updater` binding holds one pending request and clears after Diffable queues it. Send a batch of IDs in one request when an action edits several tasks.

## Configuration

- **Layout and scrolling.** Use `layoutBuilder` to choose a list, grid, vertical group, horizontal section, or custom UIKit layout for each section. Change `layoutRevision` when the layout changes independently of the items. Set `scrollDirection` and `isPagingEnabled` to control the collection’s primary scrolling behavior.
- **Snapshot scheduling.** Set `snapshotScheduler` in `configure` to prepare snapshots on a different queue. For example, `.qos(.userInitiated)` suits user-triggered updates with thread-safe identifiers. The coordinator chooses its queue on the first submission, and UIKit applies snapshots on the main actor.
- **Observing changes.** Assign `properties.onDidApplySnapshot = { debugPrint($0) }` in `configure` to log applied inserts, removals, moves, reorders, reloads, and reconfigurations. Use `stateObserver` for scroll and layout callbacks.

## Contributing

Contributions are welcome. Bug reports, examples, documentation improvements, and pull requests are all appreciated.

If you report a bug, a small reproduction and the iOS and Xcode versions you used help others see the same behavior. If you submit a pull request, include a short description of the change and how you verified it. To run the package tests in Xcode, select the **DiffableCollectionView** scheme and an iOS simulator, then choose **Product → Test**.

## License

DiffableCollectionView is released under the [MIT License](LICENSE).
