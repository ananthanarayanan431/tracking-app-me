import AppKit

/// Reading tracked time: raw segments, per-day summaries (cached), periods.
extension AppModel {
    func macSegments(_ key: String) -> [Segment] {
        var segs: [Segment] = []
        if daysAvail.contains(key) || key == Fmt.todayKey { segs = Storage.readDay(key) }
        if let c = current, Fmt.key(epoch: c.s) == key, c.e > c.s { segs.append(c) }
        return segs
    }

    func macSummary(_ key: String) -> Summary {
        let old = key < Fmt.key(Fmt.addDays(Date(), -1))
        if old, let s = cache.days[key] { return s }
        if !daysAvail.contains(key), key != Fmt.todayKey { return Summary() }
        let S = Summarizer.summarize(macSegments(key), classifier: classifier)
        if old {
            cache.days[key] = S
            cache.dirty = true
        }
        return S
    }

    func dayData(_ key: String) -> DayData {
        DayData(k: key, mac: macSummary(key))
    }

    func periodData(_ r: DayRange) -> [DayData] { r.keys.map(dayData) }

    var currentRange: DayRange { DayRange.period(period, anchor: anchor) }

    func todayAll() -> Summary { macSummary(Fmt.todayKey) }

    // MARK: Gaps (time away from the Mac)

    var awayThreshold: Double { Double(settings.awayMin ?? 20) * 60 }

    func gaps(_ segs: [Segment]) -> [Gap] {
        let s = segs.sorted { $0.s < $1.s }
        guard var me = s.first?.e else { return [] }
        var out: [Gap] = []
        for g in s.dropFirst() {
            let gap = g.s - me
            if gap >= awayThreshold, gap <= 12 * Fmt.hour {
                out.append(Gap(s: me.rounded(), e: g.s.rounded()))
            }
            me = max(me, g.e)
        }
        return out
    }

    func awayEntry(for s: Double) -> AwayEntry? { away.first { abs($0.s - s) < 90 } }

    // MARK: Export

    func exportCSV() {
        var csv = "date,app,site,page,category,type,start,end,seconds\n"
        func q(_ v: String) -> String { "\"" + v.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
        let iso = ISO8601DateFormatter()
        for k in DayRange.lastN(30).keys {
            for g in macSegments(k) {
                let (c, t) = classifier.classify(app: g.app, dom: g.dom)
                csv += [k, q(g.app), q(g.dom), q(g.title), q(c), t.label,
                        iso.string(from: Date(timeIntervalSince1970: g.s)), iso.string(from: Date(timeIntervalSince1970: g.e)),
                        String(Int(g.duration.rounded()))].joined(separator: ",") + "\n"
            }
        }
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Downloads/spent-last-30-days-\(Fmt.todayKey).csv")
        do {
            try csv.write(to: url, atomically: true, encoding: .utf8)
            NSWorkspace.shared.activateFileViewerSelecting([url])
            toast("Saved to Downloads")
        } catch {
            toast("Couldn’t save the CSV: \(error.localizedDescription)")
        }
    }
}
