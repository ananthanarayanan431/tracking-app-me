import AadatCore
import SwiftUI

/// One day's list for a full-width page: title, its own add field, and every task.
/// It never scrolls by itself; the page around it does.
public struct BoardColumn: View {
    @ObservedObject var controller: BoardController
    let list: DayBoard.List
    let autofocus: Bool
    @State private var newTitle = ""
    @FocusState private var fieldFocused: Bool

    public init(controller: BoardController, list: DayBoard.List, autofocus: Bool = false) {
        self.controller = controller
        self.list = list
        self.autofocus = autofocus
    }

    private var items: [TodoItem] {
        list == .today ? controller.board.today : controller.board.tomorrow
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            addField
            if items.isEmpty {
                Text(list == .today ? "Nothing on today’s list yet." : "Nothing planned for tomorrow yet.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 2) {
                    ForEach(items) { item in
                        TaskRow(item: item, list: list, controller: controller, roomy: true)
                            .transition(.opacity)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.easeInOut(duration: 0.2), value: controller.board)
        .onAppear {
            controller.checkDay()
            if autofocus { fieldFocused = true }
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(list == .today ? "Today" : "Tomorrow")
                .font(.system(size: 17, weight: .semibold))
            if !items.isEmpty {
                Text("\(items.count)")
                    .font(.system(size: 13).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("\(items.count) tasks")
            }
            Spacer()
            if list == .today, controller.board.doneCount > 0 {
                Button("Clear done", action: controller.clearDone)
                    .buttonStyle(.plain)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .help("Move finished tasks to Recently Deleted")
            }
            if list == .tomorrow {
                Image(systemName: "info.circle")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .help(Self.midnightHelp)
                    .accessibilityLabel(Self.midnightHelp)
            }
        }
    }

    private static let midnightHelp =
        "At midnight these tasks join Today. Unfinished tasks carry over and done tasks are cleared, even if the Mac was asleep."

    private var addField: some View {
        HStack(spacing: 10) {
            Image(systemName: "plus")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
            TextField(list == .today ? "Add a task for today" : "Add a task for tomorrow", text: $newTitle)
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .focused($fieldFocused)
                .onSubmit(add)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 38)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.primary.opacity(0.05)))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(fieldFocused ? AnyShapeStyle(.tint.opacity(0.6)) : AnyShapeStyle(Color.primary.opacity(0.08)))
        )
        .contentShape(Rectangle())
        .onTapGesture { fieldFocused = true }
    }

    private func add() {
        controller.add(newTitle, to: list)
        newTitle = ""
        fieldFocused = true
    }
}

/// Collapsible Recently Deleted list. Takes no space when nothing was deleted.
public struct DeletedSection: View {
    @ObservedObject var controller: BoardController
    /// Caps the list's height and scrolls it (menu window); nil shows every row (page).
    let maxHeight: CGFloat?
    @State private var expanded = false

    public init(controller: BoardController, maxHeight: CGFloat? = nil) {
        self.controller = controller
        self.maxHeight = maxHeight
    }

    public var body: some View {
        let deleted = controller.board.deleted
        if !deleted.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                SectionHeader(title: "Recently Deleted", count: deleted.count, expanded: $expanded) {
                    if expanded {
                        Button("Empty", action: controller.emptyDeleted)
                            .buttonStyle(.plain)
                            .font(.caption)
                            .foregroundStyle(.red)
                            .help("Delete all of these now")
                    }
                }
                if expanded {
                    if let maxHeight {
                        ScrollView { rows(deleted) }
                            .frame(maxHeight: maxHeight)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        rows(deleted)
                    }
                    Text("Deleted tasks are kept for 24 hours.")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .padding(.leading, 6)
                }
            }
        }
    }

    private func rows(_ deleted: [DeletedItem]) -> some View {
        VStack(spacing: 1) {
            ForEach(deleted) { entry in
                DeletedRow(entry: entry, controller: controller)
                    .transition(.opacity)
            }
        }
    }
}
