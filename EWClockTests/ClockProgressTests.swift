import CoreGraphics
import Foundation
import Testing

@Suite("Clock progress")
struct ClockProgressTests {
    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    @Test("Hour and minute progress include fractional seconds")
    func fractionalProgress() {
        let date = utcCalendar.date(
            from: DateComponents(
                year: 2026,
                month: 7,
                day: 16,
                hour: 12,
                minute: 30,
                second: 30,
                nanosecond: 250_000_000
            )
        )!
        let progress = ClockProgress(date: date, calendar: utcCalendar)

        #expect(
            abs(progress.hourFraction - (1_830.25 / 3_600))
                < 0.000_001
        )
        #expect(
            abs(progress.minuteFraction - (30.25 / 60))
                < 0.000_001
        )
    }

    @Test("Progress resets at hour and minute boundaries")
    func resets() {
        let date = utcCalendar.date(
            from: DateComponents(
                year: 2026,
                month: 7,
                day: 16,
                hour: 13
            )
        )!
        let progress = ClockProgress(date: date, calendar: utcCalendar)

        #expect(progress.hourFraction == 0)
        #expect(progress.minuteFraction == 0)
    }

    @Test("ClockTime and ClockProgress roll over together in fixed UTC+05:45")
    func sharedFixedOffsetRollover() {
        let zone = TimeZone(secondsFromGMT: (5 * 3_600) + (45 * 60))!
        var fixedCalendar = Calendar(identifier: .gregorian)
        fixedCalendar.timeZone = zone
        let before = utcCalendar.date(from: DateComponents(year: 2026, month: 7, day: 16, hour: 18, minute: 14, second: 59, nanosecond: 500_000_000))!
        let after = utcCalendar.date(from: DateComponents(year: 2026, month: 7, day: 16, hour: 18, minute: 15, second: 0))!

        let progressBefore = ClockProgress(date: before, calendar: fixedCalendar)
        #expect(ClockTime(date: before, timeZone: zone).segments == ["23", "59", "59"])
        #expect(abs(progressBefore.hourFraction - (3_599.5 / 3_600)) < 0.000_001)
        #expect(abs(progressBefore.minuteFraction - (59.5 / 60)) < 0.000_001)

        let progressAfter = ClockProgress(date: after, calendar: fixedCalendar)
        #expect(ClockTime(date: after, timeZone: zone).segments == ["00", "00", "00"])
        #expect(progressAfter.hourFraction == 0 && progressAfter.minuteFraction == 0)
    }

    @Test("Mid-hour reset, near-boundary progress, and DST rollovers match local hour")
    func midHourRolloverAndDSTTransitions() {
        let midHour = ClockProgress(date: utcCalendar.date(from: DateComponents(year: 2026, month: 7, day: 16, hour: 12, minute: 30))!, calendar: utcCalendar)
        #expect(abs(midHour.hourFraction - 0.5) < 0.000_001 && midHour.minuteFraction == 0)

        let almostNext = ClockProgress(date: utcCalendar.date(from: DateComponents(year: 2026, month: 7, day: 16, hour: 12, minute: 59, second: 59, nanosecond: 999_000_000))!, calendar: utcCalendar)
        #expect(abs(almostNext.hourFraction - (3_599.999 / 3_600)) < 0.000_001 && almostNext.hourFraction < 1)
        #expect(abs(almostNext.minuteFraction - (59.999 / 60)) < 0.000_001 && almostNext.minuteFraction < 1)

        var zurich = Calendar(identifier: .gregorian)
        zurich.timeZone = TimeZone(identifier: "Europe/Zurich")!
        for (month, day) in [(3, 29), (10, 25)] {
            let before = ClockProgress(date: utcCalendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 0, minute: 59, second: 59, nanosecond: 500_000_000))!, calendar: zurich)
            let after = ClockProgress(date: utcCalendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 1, minute: 0))!, calendar: zurich)
            #expect(abs(before.hourFraction - (3_599.5 / 3_600)) < 0.000_001)
            #expect(abs(before.minuteFraction - (59.5 / 60)) < 0.000_001)
            #expect(after.hourFraction == 0 && after.minuteFraction == 0)
        }
    }
}

@Suite("Clock progress layout")
struct ClockProgressLayoutTests {
    @Test("Bars use width-based thickness and elapsed widths")
    func normalGeometry() {
        let layout = ClockProgressLayout(
            availableSize: CGSize(width: 1_000, height: 400),
            hourFraction: 0.5,
            minuteFraction: 1
        )

        #expect(layout.thickness == 5)
        #expect(
            layout.topFrame
                == CGRect(x: 0, y: 0, width: 500, height: 5)
        )
        #expect(
            layout.bottomFrame
                == CGRect(
                    x: 0,
                    y: 395,
                    width: 1_000,
                    height: 5
                )
        )
    }

    @Test("Elapsed widths clamp from zero through full width")
    func clampedWidths() {
        let layout = ClockProgressLayout(
            availableSize: CGSize(width: 800, height: 300),
            hourFraction: -1,
            minuteFraction: 2
        )

        #expect(layout.topFrame.width == 0)
        #expect(layout.bottomFrame.width == 800)
    }

    @Test("Zero available width produces empty bars")
    func zeroWidth() {
        let layout = ClockProgressLayout(
            availableSize: CGSize(width: 0, height: 300),
            hourFraction: 0.5,
            minuteFraction: 0.5
        )

        #expect(layout.thickness == 0)
        #expect(layout.topFrame.width == 0)
        #expect(layout.bottomFrame.width == 0)
        #expect(layout.bottomFrame.minY == 300)
    }

    @Test("Thickness clamps to a degenerate available height")
    func degenerateHeight() {
        let layout = ClockProgressLayout(
            availableSize: CGSize(width: 1_000, height: 1),
            hourFraction: 0.5,
            minuteFraction: 0.5
        )

        #expect(layout.thickness == 1)
        #expect(layout.topFrame.minY == 0)
        #expect(layout.bottomFrame.minY == 0)
    }

    @Test("Zero height, negative sizes, and orientations keep bar invariants")
    func zeroHeightNegativeAndFlushEdges() {
        let zeroHeight = ClockProgressLayout(availableSize: CGSize(width: 1_000, height: 0), hourFraction: 0.5, minuteFraction: 0.25)
        #expect(zeroHeight.thickness == 0 && zeroHeight.topFrame.isEmpty && zeroHeight.bottomFrame.isEmpty)

        let negative = ClockProgressLayout(availableSize: CGSize(width: -100, height: -50), hourFraction: 0.5, minuteFraction: 0.5)
        #expect(negative.thickness == 0 && negative.topFrame == .zero && negative.bottomFrame == .zero)

        for size in [CGSize(width: 393, height: 852), CGSize(width: 852, height: 393), CGSize(width: 1_000, height: 400)] {
            let layout = ClockProgressLayout(availableSize: size, hourFraction: 0.25, minuteFraction: 0.75)
            let expectedThickness = 0.005 * size.width
            #expect(abs(layout.thickness - expectedThickness) < 0.000_001)
            #expect(layout.topFrame.minX == 0 && layout.topFrame.minY == 0)
            #expect(abs(layout.topFrame.width - (0.25 * size.width)) < 0.000_001)
            #expect(layout.bottomFrame.minX == 0 && abs(layout.bottomFrame.maxY - size.height) < 0.000_001)
            #expect(abs(layout.bottomFrame.width - (0.75 * size.width)) < 0.000_001)
        }
    }
}
