import SwiftUI

/// Everything you do daily, in one place: tick each day and the count goes up.
struct TrackerPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let items = model.habits
        let quick = AppModel.quickHabits.filter { q in !items.contains { $0.name == q.name } }
        VStack(spacing: 16) {
            if items.isEmpty {
                Card(padding: 28) {
                    CardHeader(title: "What do you want to do every day?")
                    Note("Add it once, then tick it each day. Spent counts your days and keeps your streak. Start with one of these, or make your own.")
                    FlowRow(spacing: 8) {
                        ForEach(quick, id: \.name) { q in
                            Button("+ \(q.name)") {
                                model.addHabit(name: q.name, kind: q.kind, unit: q.unit, target: q.target)
                                model.toast("Added \(q.name)")
                            }
                            .spentButton(compact: true)
                        }
                    }
                }
            } else {
                ForEach(items) { TrackerCard(habit: $0) }
                TrackerVsScreenTime()
            }
        }
    }
}

private struct TrackerCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.skin) private var skin
    var habit: Habit
    @State private var confirmDelete = false

    var body: some View {
        let h = habit
        let color = Color(hex: h.color)
        let numbers = model.dayNumbers(h)
        let stats = model.habitStats(h)
        Card(padding: 22) {
            HStack(spacing: 20) {
                VStack(spacing: 0) {
                    Text("\(numbers.count)").font(.system(size: 40, weight: .bold)).monospacedDigit()
                        .foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.5)
                    Text(numbers.count == 1 ? "day" : "days").font(.system(size: 12)).foregroundStyle(skin.muted)
                }
                .frame(width: 88, height: 88)
                .background(color.opacity(0.1), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityElement(children: .combine)
                VStack(alignment: .leading, spacing: 4) {
                    Text(h.name).font(.system(size: 22, weight: .bold)).lineLimit(1)
                    Text(details(h, first: numbers.keys.min())).font(.system(size: 13)).foregroundStyle(skin.muted).lineLimit(2)
                }
                Spacer(minLength: 12)
                todayButton(h, color)
                Menu {
                    Button("Add time or note…") { openEntry(Fmt.todayKey) }
                    Button("Edit…") { model.trackerForm = .edit(h.id) }
                    Divider()
                    Button("Delete…", role: .destructive) { confirmDelete = true }
                } label: {
                    Image(systemName: "ellipsis").font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(skin.muted).frame(width: 32, height: 32).contentShape(Rectangle())
                }
                .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
                .accessibilityLabel("Options for \(h.name)")
            }
            StatGrid(items: [
                ("\(stats.cur)", "Current streak"), ("\(stats.best)", "Best streak"), ("\(stats.rate)%", "Last 30 days"),
                h.kind == .number
                    ? ("\(MenuBarContent.num((stats.total * 10).rounded() / 10)) \(h.unit)", "Total in 30 days")
                    : (stats.avgAt.map { Fmt.timeOfDay($0 * 60) } ?? "–", "Usual time"),
            ])
            SectionLabel(text: "Last 30 days")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 32, maximum: 44), spacing: 6)], alignment: .leading, spacing: 8) {
                ForEach(Fmt.lastNKeys(30), id: \.self) { dayDot($0, h, color, numbers[$0]) }
            }
        }
        .confirmationDialog("Delete “\(h.name)”?", isPresented: $confirmDelete) {
            Button("Delete", role: .destructive) { model.deleteHabit(h.id) }
        } message: {
            Text("It will no longer be tracked or counted.")
        }
    }

    private func details(_ h: Habit, first: String?) -> String {
        var parts = [h.daysText]
        if h.kind == .number { parts.insert(h.target > 0 ? "\(MenuBarContent.num(h.target)) \(h.unit) a day" : "Any amount", at: 0) }
        if !h.remind.isEmpty { parts.append("reminder \(h.remind)") }
        parts.append(first.map { "since \(Fmt.shortDate($0))" } ?? "not started yet")
        return parts.joined(separator: " · ")
    }

    private func openEntry(_ key: String) {
        model.habitEntryTarget = HabitEntryTarget(habitID: habit.id, key: key)
    }

    private func todayButton(_ h: Habit, _ color: Color) -> some View {
        let k = Fmt.todayKey
        let done = model.isDone(h, k)
        let v = model.entry(h.id, k)?.v ?? 0
        let label = h.kind == .number && (v > 0 || !done)
            ? (v > 0 ? "\(MenuBarContent.num(v)) \(h.unit) today" : "Log today")
            : (done ? "Done today" : "Mark today")
        return Button { model.toggleHabit(h.id, k) } label: {
            HStack(spacing: 8) {
                if done { Icon(.check, size: 16) }
                Text(label)
            }
            .font(.system(size: 15, weight: .semibold))
            .padding(.horizontal, 18).frame(minHeight: 44)
            .foregroundStyle(done ? Color.black.opacity(0.8) : color)
            .background(done ? color : color.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// A done day shows its running count; any other day shows a quiet date.
    private func dayDot(_ k: String, _ h: Habit, _ color: Color, _ number: Int?) -> some View {
        let today = k == Fmt.todayKey
        let editable = Fmt.isEditable(k)
        let e = model.entry(h.id, k)
        var tip = "\(Fmt.weekdayName(k)) \(Fmt.shortDate(k))"
        tip += number.map { " · day \($0)" } ?? (h.scheduled(k) ? " · not done" : " · rest day")
        if let at = e?.at, !at.isEmpty { tip += " at \(at)" }
        if h.kind == .number, let v = e?.v, v > 0 { tip += " · \(MenuBarContent.num(v)) \(h.unit)" }
        if let n = e?.note, !n.isEmpty { tip += " · \(n)" }
        if !editable { tip += " · locked" }
        return Button { model.toggleHabit(h.id, k) } label: {
            VStack(spacing: 3) {
                ZStack {
                    Circle().fill(number != nil ? color : skin.panel2)
                    Circle().stroke(today ? skin.ink : number != nil ? .clear : skin.line, lineWidth: today ? 1.5 : 1)
                    if let number {
                        Text("\(number)").font(.system(size: 12, weight: .bold)).monospacedDigit()
                            .minimumScaleFactor(0.6).lineLimit(1).padding(.horizontal, 3)
                            .foregroundStyle(Color.black.opacity(0.8))
                    }
                }
                .frame(width: 32, height: 32)
                Text("\(Fmt.calendar.component(.day, from: Fmt.date(k)))").font(.system(size: 10))
                    .foregroundStyle(today ? skin.ink : skin.dim)
            }
            .opacity(number == nil && !h.scheduled(k) ? 0.4 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(editable)
        .overlay { Color.clear.contentShape(Rectangle()).allowsHitTesting(!editable).help(tip) }
        .help(tip)
        .contextMenu { if editable { Button("Add time or note…") { openEntry(k) } } }
        .accessibilityLabel(tip)
    }
}

/// Add or edit one tracked thing.
struct TrackerFormSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.skin) private var skin
    @Environment(\.dismiss) private var dismiss
    var target: TrackerFormTarget
    @State private var name = ""
    @State private var kind: HabitKind = .check
    @State private var unit = ""
    @State private var goal = ""
    @State private var remind = ""
    @State private var days: Set<Int> = Set(0...6)
    @State private var color = AppModel.habitColors[0]

    private var editing: Habit? {
        if case .edit(let id) = target { return model.habit(id) }
        return nil
    }
    private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }
    private var trimmedRemind: String { remind.trimmingCharacters(in: .whitespaces) }
    private var remindOK: Bool {
        guard !trimmedRemind.isEmpty else { return true }
        guard trimmedRemind.count <= 5, let m = Fmt.hmToMinutes(trimmedRemind) else { return false }
        return m < 1440 && (Int(trimmedRemind.suffix(2)) ?? 60) < 60
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(editing == nil ? "New tracker" : "Edit tracker").font(.system(size: 20, weight: .bold))
            Labeled(label: "What do you want to do?") { TextField("Writing", text: $name).spentField() }
            Labeled(label: "How do you track it?") {
                Seg(options: [(.check, "Tick it off"), (.number, "Log an amount")], selection: $kind)
            }
            if kind == .number {
                HStack(spacing: 12) {
                    Labeled(label: "Daily target") { TextField("5", text: $goal).spentField() }
                    Labeled(label: "Unit") { TextField("km", text: $unit).spentField() }
                }
            }
            Labeled(label: "Which days") {
                HStack(spacing: 4) {
                    ForEach([1, 2, 3, 4, 5, 6, 0], id: \.self) { d in
                        Button(Fmt.weekdays[d]) {
                            if days.contains(d) { days.remove(d) } else { days.insert(d) }
                        }
                        .spentButton(days.contains(d) ? .primary : .normal, compact: true)
                    }
                }
            }
            HStack(alignment: .top, spacing: 24) {
                Labeled(label: "Reminder (optional)") {
                    TextField("21:30", text: $remind).spentField().frame(width: 110)
                    if !remindOK { Text("Use a time like 21:30").font(.system(size: 12)).foregroundStyle(skin.bad) }
                }
                Labeled(label: "Colour") { SwatchPicker(colors: AppModel.habitColors, selection: $color).frame(minHeight: 32) }
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.spentButton(.ghost).keyboardShortcut(.cancelAction)
                Button(editing == nil ? "Add tracker" : "Save changes") { save() }
                    .spentButton(.primary).keyboardShortcut(.defaultAction)
                    .disabled(trimmedName.isEmpty || days.isEmpty || !remindOK)
            }
        }
        .padding(26)
        .frame(width: 480)
        .background(skin.panel)
        .foregroundStyle(skin.ink)
        .onAppear(perform: load)
    }

    private func load() {
        guard let h = editing else {
            color = AppModel.habitColors[model.habits.count % AppModel.habitColors.count]
            return
        }
        name = h.name
        kind = h.kind
        unit = h.unit
        goal = h.target > 0 ? MenuBarContent.num(h.target) : ""
        remind = h.remind
        days = Set(h.days.isEmpty ? Array(0...6) : h.days)
        color = h.color
    }

    private func save() {
        let amount = Double(goal.replacingOccurrences(of: ",", with: ".")) ?? 0
        if var h = editing {
            h.name = trimmedName; h.kind = kind; h.unit = unit; h.target = amount
            h.remind = trimmedRemind; h.days = days.sorted(); h.color = color
            model.updateHabit(h)
            model.toast("Changes saved")
        } else {
            model.addHabit(name: trimmedName, kind: kind, unit: unit, target: amount,
                           days: days.sorted(), remind: trimmedRemind, color: color)
            model.toast("Added \(trimmedName)")
        }
        if !trimmedRemind.isEmpty, !model.notificationsAllowed { Task { await model.enableNotifications() } }
        dismiss()
    }
}

/// Average day when it was done vs scheduled days when it was not.
private struct TrackerVsScreenTime: View {
    @Environment(AppModel.self) private var model
    @Environment(\.skin) private var skin

    var body: some View {
        let _ = model.revision
        let t = Fmt.todayKey
        let sd = Fmt.lastNKeys(60).filter { $0 != t }.map { (k: $0, s: model.dayData($0).mac) }.filter { $0.s.t > 0 }
        Card {
            CardHeader(title: "Tracker vs screen time", sub: "Last 60 days")
            Note("Your average day when you did it, compared with scheduled days you didn’t. Green means better.")
            HStack {
                Text("Tracker").frame(maxWidth: .infinity, alignment: .leading)
                Text("Screen time").frame(width: 90, alignment: .trailing)
                Text("Distracting").frame(width: 90, alignment: .trailing)
                Text("Score").frame(width: 60, alignment: .trailing)
            }
            .font(.system(size: 11, weight: .semibold)).foregroundStyle(skin.dim)
            ForEach(model.habits) { h in
                let a = sd.filter { model.isDone(h, $0.k) }
                let b = sd.filter { h.scheduled($0.k) && !model.isDone(h, $0.k) }
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Circle().fill(Color(hex: h.color)).frame(width: 8, height: 8)
                            Text(h.name).fontWeight(.semibold).lineLimit(1)
                        }
                        Text("\(a.count) days with · \(b.count) without").font(.system(size: 11)).foregroundStyle(skin.dim)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if a.count < 2 || b.count < 2 {
                        Text("Needs a few more days with and without it.").font(.system(size: 12)).foregroundStyle(skin.muted)
                    } else {
                        cmp(avg(a) { $0.t }, avg(b) { $0.t }, lowerBetter: true, fmt: Fmt.duration).frame(width: 90, alignment: .trailing)
                        cmp(avg(a) { $0.distracting }, avg(b) { $0.distracting }, lowerBetter: true, fmt: Fmt.duration).frame(width: 90, alignment: .trailing)
                        let sa = scoreAvg(a), sb = scoreAvg(b)
                        cmp(sa ?? 0, sb ?? 0, lowerBetter: false, fmt: { "\(Int($0))" }).frame(width: 60, alignment: .trailing)
                    }
                }
                .font(.system(size: 13))
                .padding(.vertical, 4)
            }
        }
    }

    private func avg(_ arr: [(k: String, s: Summary)], _ f: (Summary) -> Double) -> Double {
        arr.reduce(0) { $0 + f($1.s) } / Double(max(arr.count, 1))
    }

    private func scoreAvg(_ arr: [(k: String, s: Summary)]) -> Double? {
        let v = arr.compactMap { $0.s.score }
        return v.isEmpty ? nil : Double(v.reduce(0, +)) / Double(v.count)
    }

    private func cmp(_ a: Double, _ b: Double, lowerBetter: Bool, fmt: @escaping (Double) -> String) -> some View {
        let diff = a - b
        let better = lowerBetter ? diff < 0 : diff > 0
        return VStack(alignment: .trailing, spacing: 1) {
            HStack(spacing: 3) {
                Text(fmt(a))
                if abs(diff) > 0.5 { Text(diff > 0 ? "▲" : "▼").foregroundStyle(better ? skin.good : skin.bad) }
            }
            Text("vs \(fmt(b))").font(.system(size: 11)).foregroundStyle(skin.dim)
        }
    }
}
