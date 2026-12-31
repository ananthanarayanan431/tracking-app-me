import Testing
@testable import Spent

struct TrackerTests {
    @Test func countGoesUpInDateOrder() {
        let n = numberedDays(["2026-12-03", "2026-12-01", "2026-12-02"])
        #expect(n == ["2026-12-01": 1, "2026-12-02": 2, "2026-12-03": 3])
    }

    @Test func missedDaysDoNotResetTheCount() {
        let n = numberedDays(["2026-11-30", "2026-12-05"])
        #expect(n["2026-12-05"] == 2)
        #expect(n["2026-12-01"] == nil)
    }

    @Test func nothingDoneIsZero() {
        #expect(numberedDays([]).isEmpty)
    }
}
