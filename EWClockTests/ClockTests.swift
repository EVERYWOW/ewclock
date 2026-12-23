import CoreGraphics
import CoreText
import Foundation
import Testing

@Suite("Clock time")
struct ClockTimeTests {
    private let utc = TimeZone(secondsFromGMT: 0)!

    @Test("Midnight is represented in 24-hour format")
    func midnight() {
        let time = ClockTime(date: date("2026-07-15T00:00:00Z"), timeZone: utc)

        #expect(time.hours == "00")
        #expect(time.minutes == "00")
        #expect(time.seconds == "00")
    }

    @Test("Noon is represented in 24-hour format")
    func noon() {
        let time = ClockTime(date: date("2026-07-15T12:00:00Z"), timeZone: utc)

        #expect(time.hours == "12")
        #expect(time.minutes == "00")
        #expect(time.seconds == "00")
    }

    @Test("Single-digit components are zero padded")
    func padding() {
        let time = ClockTime(date: date("2026-07-15T03:04:05Z"), timeZone: utc)

        #expect(time.hours == "03")
        #expect(time.minutes == "04")
        #expect(time.seconds == "05")
    }

    @Test("An explicit time zone controls calendar conversion")
    func explicitTimeZone() {
        let zurich = TimeZone(identifier: "Europe/Zurich")!
        let time = ClockTime(date: date("2026-01-15T23:07:09Z"), timeZone: zurich)

        #expect(time.hours == "00")
        #expect(time.minutes == "07")
        #expect(time.seconds == "09")
    }

    @Test("Segments expose the three fixed clock fields")
    func segments() {
        let time = ClockTime(date: date("2026-07-15T07:08:09Z"), timeZone: utc)

        #expect(time.segments == ["07", "08", "09"])
    }

    struct RolloverCase: Sendable {
        let iso: String
        let zoneID: String
        let subsecond: TimeInterval
        let expected: [String]
    }

    @Test(
        "Rollovers, 24-hour times, DST, and sub-second flooring follow local zone",
        arguments: [
            RolloverCase(iso: "2026-07-15T13:05:09Z", zoneID: "UTC", subsecond: 0, expected: ["13", "05", "09"]),
            RolloverCase(iso: "2026-07-15T23:59:59Z", zoneID: "UTC", subsecond: 0.999, expected: ["23", "59", "59"]),
            RolloverCase(iso: "2026-07-16T00:00:00Z", zoneID: "UTC", subsecond: 0, expected: ["00", "00", "00"]),
            RolloverCase(iso: "2026-01-15T22:59:59Z", zoneID: "Europe/Zurich", subsecond: 0, expected: ["23", "59", "59"]),
            RolloverCase(iso: "2026-01-15T23:00:00Z", zoneID: "Europe/Zurich", subsecond: 0, expected: ["00", "00", "00"]),
            RolloverCase(iso: "2026-03-29T00:59:59Z", zoneID: "Europe/Zurich", subsecond: 0, expected: ["01", "59", "59"]),
            RolloverCase(iso: "2026-03-29T01:00:00Z", zoneID: "Europe/Zurich", subsecond: 0, expected: ["03", "00", "00"]),
            RolloverCase(iso: "2026-10-25T00:59:59Z", zoneID: "Europe/Zurich", subsecond: 0, expected: ["02", "59", "59"]),
            RolloverCase(iso: "2026-10-25T01:00:00Z", zoneID: "Europe/Zurich", subsecond: 0, expected: ["02", "00", "00"]),
            RolloverCase(iso: "2026-01-15T18:29:59Z", zoneID: "Asia/Kolkata", subsecond: 0, expected: ["23", "59", "59"]),
            RolloverCase(iso: "2026-01-15T18:30:00Z", zoneID: "Asia/Kolkata", subsecond: 0, expected: ["00", "00", "00"]),
        ]
    )
    func rolloversAndLocalZones(_ testCase: RolloverCase) {
        let zone = testCase.zoneID == "UTC" ? utc : TimeZone(identifier: testCase.zoneID)!
        let time = ClockTime(date: date(testCase.iso).addingTimeInterval(testCase.subsecond), timeZone: zone)
        #expect(time.segments == testCase.expected)
    }

    @Test("Two-digit formatter matches POSIX table across 0...99 and falls back")
    func twoDigitsTableAndFallback() {
        let posix = Locale(identifier: "en_US_POSIX")
        for value in 0...99 {
            #expect(ClockTime.twoDigits(value) == String(format: "%02d", locale: posix, value))
        }
        #expect(ClockTime.twoDigits(100) == "100")
    }

    private func date(_ value: String) -> Date {
        ISO8601DateFormatter().date(from: value)!
    }
}

@Suite("Clock typography")
struct ClockTypographyTests {
    @Test("The first line uses 98 percent width and seconds use two-thirds size")
    func widthEquation() throws {
        try BrandFont.register()
        let metrics = ClockTypography.metrics(
            fontName: BrandFont.postScriptName,
            referenceSize: 100
        )

        #expect(
            metrics.mainReferenceAdvance
                == (2 * metrics.segmentAdvance) + metrics.colonAdvance
        )

        let availableWidth = 1_200.0
        let layout = ClockTypography.layout(
            availableSize: CGSize(width: availableWidth, height: 1_000),
            metrics: metrics
        )

        #expect(
            abs(layout.mainRunWidth - (0.98 * availableWidth))
                < 0.000_001
        )
        #expect(
            abs(
                layout.secondsFontSize
                    - ((2.0 / 3.0) * layout.mainFontSize)
            ) < 0.000_001
        )
        #expect(
            abs(layout.lineGap - (0.1 * layout.mainFontSize))
                < 0.000_001
        )
        #expect(
            ClockTypography.mainInkLeadingInset(
                availableWidth: availableWidth,
                metrics: metrics,
                leadingSegment: "08"
            ) > (0.01 * availableWidth)
        )
        #expect(
            ClockTypography.mainInkLeadingInset(
                availableWidth: availableWidth,
                metrics: metrics,
                leadingSegment: "08"
            )
                > ClockTypography.mainInkLeadingInset(
                    availableWidth: availableWidth,
                    metrics: metrics,
                    leadingSegment: "00"
                )
        )
        #expect(
            abs(
                layout.blockHeight
                    - (
                        layout.mainLineHeight
                            + layout.lineGap
                            + layout.secondsLineHeight
                    )
            ) < 0.000_001
        )
    }

    @Test("Seconds shrink to preserve vertical margins")
    func heightLimitedSeconds() throws {
        try BrandFont.register()
        let metrics = ClockTypography.metrics(
            fontName: BrandFont.postScriptName,
            referenceSize: 100
        )
        let unconstrained = ClockTypography.layout(
            availableSize: CGSize(width: 1_200, height: 1_000),
            metrics: metrics
        )

        #expect(
            abs(
                unconstrained.secondsFontSize
                    - ((2.0 / 3.0) * unconstrained.mainFontSize)
            ) < 0.000_001
        )

        let halfSecondsHeight = unconstrained.secondsLineHeight / 2
        let constrainedHeight = (
            unconstrained.mainLineHeight
                + unconstrained.lineGap
                + halfSecondsHeight
        ) / 0.9
        let constrained = ClockTypography.layout(
            availableSize: CGSize(
                width: 1_200,
                height: constrainedHeight
            ),
            metrics: metrics
        )

        #expect(
            abs(
                constrained.secondsFontSize
                    - (unconstrained.secondsFontSize / 2)
            ) < 0.000_001
        )
        #expect(
            abs(constrained.blockHeight - (0.9 * constrainedHeight))
                < 0.000_001
        )
        #expect(
            abs(
                constrained.blockOriginY(canvasHeight: constrainedHeight)
                    - (0.05 * constrainedHeight)
            ) < 0.000_001
        )

        let secondsFreeHeight = (
            unconstrained.mainLineHeight + unconstrained.lineGap
        ) / 0.9 - 1
        let secondsFree = ClockTypography.layout(
            availableSize: CGSize(
                width: 1_200,
                height: secondsFreeHeight
            ),
            metrics: metrics
        )

        #expect(secondsFree.secondsFontSize == 0)
        #expect(secondsFree.secondsLineHeight == 0)

        let time = ClockTime(
            date: Date(timeIntervalSince1970: 0),
            timeZone: TimeZone(secondsFromGMT: 0)!
        )
        let canvasSize = CGSize(
            width: 1_200,
            height: secondsFreeHeight
        )
        let path = ClockTypography.glyphPath(
            time: time,
            layout: secondsFree,
            canvasSize: canvasSize,
            fontName: BrandFont.postScriptName
        )
        let mainLineMaxY = secondsFree.blockOriginY(
            canvasHeight: canvasSize.height
        ) + secondsFree.mainLineHeight

        #expect(!path.isEmpty)
        #expect(
            path.boundingBoxOfPath.maxY <= mainLineMaxY + 0.000_001
        )
    }

    @Test("Metrics match independent CoreText line measurements")
    func metricsMatchMeasuredAdvances() throws {
        try BrandFont.register()
        let referenceSize = 100.0
        let font = CTFontCreateWithName(
            BrandFont.postScriptName as CFString,
            referenceSize,
            nil
        )
        let metrics = ClockTypography.metrics(
            fontName: BrandFont.postScriptName,
            referenceSize: referenceSize
        )

        let measurements = (0...99).map { value in
            let text = twoDigits(value)
            return (text: text, advance: measuredAdvance(of: text, in: font))
        }
        let maximumAdvance = measurements.map(\.advance).max()!
        let widestSegments = measurements
            .filter { abs($0.advance - maximumAdvance) < 0.000_001 }
            .map(\.text)

        #expect(abs(metrics.segmentAdvance - maximumAdvance) < 0.000_001)
        #expect(metrics.widestSegment == "00")
        #expect(widestSegments == ["00", "04", "40", "44"])
        #expect(
            abs(metrics.colonAdvance - measuredAdvance(of: ":", in: font))
                < 0.000_001
        )
    }

    @Test("Registration is idempotent and defaultMetrics matches explicit metrics")
    func approvedFontIsRegistered() throws {
        try BrandFont.register()
        try BrandFont.register()

        let font = CTFontCreateWithName(BrandFont.postScriptName as CFString, 100, nil)
        let resolvedName = CTFontCopyPostScriptName(font) as String
        let explicitMetrics = ClockTypography.metrics(
            fontName: BrandFont.postScriptName,
            referenceSize: 100
        )

        #expect(resolvedName == BrandFont.postScriptName)
        #expect(ClockTypography.defaultMetrics == explicitMetrics)
    }

    @Test("Every two-character value uses fixed two-line slot centers")
    func everyValueUsesFixedSlotCenters() throws {
        try BrandFont.register()
        let metrics = ClockTypography.metrics(
            fontName: BrandFont.postScriptName,
            referenceSize: 100
        )
        let layout = ClockTypography.layout(
            availableSize: CGSize(width: 1_000, height: 1_000),
            metrics: metrics
        )
        let canvasSize = CGSize(width: 1_000, height: layout.blockHeight + 200)
        let expectedCenters = layout
            .mainSlots(hours: "00", minutes: "00")
            .map(\.centerX)
        let expectedSecondsCenter = layout.secondsSlot(seconds: "00").centerX
        let font = CTFontCreateWithName(
            BrandFont.postScriptName as CFString,
            metrics.referenceSize,
            nil
        )

        for value in 0...99 {
            let text = twoDigits(value)
            let slots = layout.mainSlots(hours: text, minutes: text)

            #expect(measuredAdvance(of: text, in: font) <= metrics.segmentAdvance)
            #expect(slots.map(\.text) == [text, ":", text])
            #expect(slots.map(\.centerX) == expectedCenters)
            #expect(layout.secondsSlot(seconds: text).centerX == expectedSecondsCenter)
        }

        let utc = TimeZone(secondsFromGMT: 0)!
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc

        for hour in 0...23 {
            let date = calendar.date(from: DateComponents(year: 2026, month: 7, day: 15, hour: hour, minute: (hour * 5) % 60, second: 59 - hour))!
            let time = ClockTime(date: date, timeZone: utc)
            let path = ClockTypography.glyphPath(time: time, layout: layout, canvasSize: canvasSize, fontName: BrandFont.postScriptName)
            let bounds = path.boundingBoxOfPath
            let expectedInset = ClockTypography.mainInkLeadingInset(availableWidth: canvasSize.width, metrics: metrics, leadingSegment: time.hours)
            #expect(!path.isEmpty)
            #expect(bounds.minX >= 0 && bounds.maxX <= canvasSize.width)
            #expect(bounds.minY >= 0 && bounds.maxY <= canvasSize.height)
            #expect(abs(bounds.minX - expectedInset) < 0.05)
        }

        let midnightPath = ClockTypography.glyphPath(
            time: ClockTime(date: Date(timeIntervalSince1970: 0), timeZone: utc),
            layout: layout,
            canvasSize: canvasSize,
            fontName: BrandFont.postScriptName
        )
        #expect(midnightPath.boundingBoxOfPath.minX >= 10)
        #expect(midnightPath.boundingBoxOfPath.maxX <= 990)
        #expect(abs(layout.blockOriginY(canvasHeight: canvasSize.height) - 100) < 0.000_001)
        #expect(abs(layout.mainRunWidth - 980) < 0.000_001)
    }

    @Test("Zero available width produces an empty glyph path and zero inset")
    func zeroWidthProducesEmptyGlyphPath() throws {
        try BrandFont.register()
        let metrics = ClockTypography.metrics(fontName: BrandFont.postScriptName, referenceSize: 100)
        let canvasSize = CGSize(width: 0, height: 400)
        let layout = ClockTypography.layout(availableSize: canvasSize, metrics: metrics)
        let time = ClockTime(date: Date(timeIntervalSince1970: 0), timeZone: TimeZone(secondsFromGMT: 0)!)
        let path = ClockTypography.glyphPath(time: time, layout: layout, canvasSize: canvasSize, fontName: BrandFont.postScriptName)

        #expect(layout.mainFontSize == 0 && layout.secondsFontSize == 0)
        #expect(path.isEmpty)
        #expect(ClockTypography.mainInkLeadingInset(availableWidth: 0, metrics: metrics, leadingSegment: "00") == 0)
    }

    @Test("Window sizes preserve margins and height constraints leave leading ink unchanged")
    func constrainedWindowSizesAndReferenceInk() throws {
        try BrandFont.register()
        let metrics = ClockTypography.metrics(fontName: BrandFont.postScriptName, referenceSize: 100)
        let sizes = [
            CGSize(width: 393, height: 852),
            CGSize(width: 852, height: 393),
            CGSize(width: 1_000, height: 400),
            CGSize(width: 1_400, height: 180),
            CGSize(width: 300, height: 900),
        ]
        for size in sizes {
            let layout = ClockTypography.layout(availableSize: size, metrics: metrics)
            let maxSeconds = (2.0 / 3.0) * layout.mainFontSize
            #expect(abs(layout.mainRunWidth - (0.98 * size.width)) < 0.000_001)
            #expect(layout.secondsFontSize >= 0 && layout.secondsFontSize <= maxSeconds + 0.000_001)
            if layout.secondsFontSize > 0 {
                #expect(layout.blockHeight <= (0.9 * size.height) + 0.000_001)
                #expect(layout.blockOriginY(canvasHeight: size.height) >= (0.05 * size.height) - 0.000_001)
                if layout.secondsFontSize < maxSeconds - 0.000_001 {
                    #expect(abs(layout.blockHeight - (0.9 * size.height)) < 0.000_001)
                }
            }
        }
        let portrait = ClockTypography.layout(availableSize: CGSize(width: 393, height: 852), metrics: metrics)
        #expect(abs(portrait.secondsFontSize - ((2.0 / 3.0) * portrait.mainFontSize)) < 0.000_001)
        #expect(ClockTypography.layout(availableSize: CGSize(width: 1_400, height: 180), metrics: metrics).secondsFontSize == 0)

        let referenceWidth = metrics.mainReferenceAdvance / 0.98
        let referenceSize = CGSize(width: referenceWidth, height: 1_000)
        let referenceLayout = ClockTypography.layout(availableSize: referenceSize, metrics: metrics)
        let unconstrained = ClockTypography.layout(availableSize: CGSize(width: 1_000, height: 1_000), metrics: metrics)
        let zeroSecondsSize = CGSize(width: 1_000, height: ((unconstrained.mainLineHeight + unconstrained.lineGap) / 0.9) - 1)
        let zeroSecondsLayout = ClockTypography.layout(availableSize: zeroSecondsSize, metrics: metrics)
        let utc = TimeZone(secondsFromGMT: 0)!
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc

        for hour in [0, 1, 8, 11, 23] {
            let time = ClockTime(date: calendar.date(from: DateComponents(year: 2026, month: 7, day: 15, hour: hour))!, timeZone: utc)
            let refInset = ClockTypography.mainInkLeadingInset(availableWidth: referenceWidth, metrics: metrics, leadingSegment: time.hours)
            let inset1000 = ClockTypography.mainInkLeadingInset(availableWidth: 1_000, metrics: metrics, leadingSegment: time.hours)
            let refPath = ClockTypography.glyphPath(time: time, layout: referenceLayout, canvasSize: referenceSize, fontName: BrandFont.postScriptName)
            let zeroPath = ClockTypography.glyphPath(time: time, layout: zeroSecondsLayout, canvasSize: zeroSecondsSize, fontName: BrandFont.postScriptName)
            #expect(abs(refPath.boundingBoxOfPath.minX - refInset) < 0.001)
            #expect(abs(zeroPath.boundingBoxOfPath.minX - inset1000) < 0.05)
        }
    }

    private func twoDigits(_ value: Int) -> String {
        String(
            format: "%02d",
            locale: Locale(identifier: "en_US_POSIX"),
            value
        )
    }

    private func measuredAdvance(of text: String, in font: CTFont) -> CGFloat {
        let fontAttribute = NSAttributedString.Key(kCTFontAttributeName as String)
        let attributedText = NSAttributedString(
            string: text,
            attributes: [fontAttribute: font]
        )
        let line = CTLineCreateWithAttributedString(attributedText)

        return CTLineGetTypographicBounds(line, nil, nil, nil)
    }
}

@Suite("EVERYWOW logo layout")
struct EverywowLogoLayoutTests {
    @Test("Artwork uses sixteen percent width and equal clock edge insets")
    func artworkGeometry() {
        let layout = EverywowLogoLayout(
            availableSize: CGSize(width: 1_000, height: 400),
            edgeInset: 30
        )

        #expect(abs(layout.artworkFrame.width - 160) < 0.000_001)
        #expect(abs(layout.artworkFrame.minX - 30) < 0.000_001)
        #expect(abs(layout.artworkFrame.maxY - 370) < 0.000_001)
        #expect(
            abs(
                layout.artworkFrame.width / layout.artworkFrame.height
                    - EverywowLogoLayout.artworkAspectRatio
            ) < 0.000_001
        )
        #expect(layout.hitTargetFrame.width >= 44)
        #expect(layout.hitTargetFrame.height >= 44)
        #expect(
            CGRect(origin: .zero, size: layout.availableSize)
                .contains(layout.hitTargetFrame)
        )
    }

    @Test("Hit target clamps to bounds without moving artwork")
    func hitTargetClamping() {
        let layout = EverywowLogoLayout(
            availableSize: CGSize(width: 100, height: 60),
            edgeInset: 3
        )

        #expect(abs(layout.artworkFrame.minX - 3) < 0.000_001)
        #expect(abs(layout.artworkFrame.maxY - 57) < 0.000_001)
        #expect(layout.hitTargetFrame.minX == 0)
        #expect(layout.hitTargetFrame.maxY == 60)
    }

    @Test("Large, tiny, and zero containers size and clamp logo hit targets")
    func largeTinyAndZeroContainers() {
        let large = EverywowLogoLayout(availableSize: CGSize(width: 2_000, height: 1_000), edgeInset: 40)
        #expect(large.artworkFrame.height > 44)
        #expect(abs(large.artworkFrame.minX - 40) < 0.000_001)
        #expect(abs(1_000 - large.artworkFrame.maxY - 40) < 0.000_001)
        #expect(abs(large.hitTargetFrame.minX - large.artworkFrame.minX) < 0.000_001)
        #expect(abs(large.hitTargetFrame.minY - large.artworkFrame.minY) < 0.000_001)
        #expect(abs(large.hitTargetFrame.width - large.artworkFrame.width) < 0.000_001)
        #expect(abs(large.hitTargetFrame.height - large.artworkFrame.height) < 0.000_001)

        let tiny = EverywowLogoLayout(availableSize: CGSize(width: 30, height: 20), edgeInset: 2)
        #expect(abs(tiny.artworkFrame.minX - 2) < 0.000_001 && abs(tiny.artworkFrame.maxY - 18) < 0.000_001)
        #expect(tiny.hitTargetFrame == CGRect(x: 0, y: 0, width: 30, height: 20))

        let zero = EverywowLogoLayout(availableSize: .zero, edgeInset: 0)
        #expect(zero.artworkFrame == .zero && zero.hitTargetFrame == .zero)
    }
}

@Suite("Mac window control visibility")
struct WindowControlVisibilityStateTests {
    @Test("Controls start hidden and hide two seconds after activity")
    func inactivityDeadline() {
        var state = WindowControlVisibilityState()

        #expect(!state.isVisible)
        state.recordPointerActivity(at: .zero)
        #expect(state.isVisible)
        #expect(state.nextHideDeadline == .seconds(2))

        state.update(at: .seconds(1.999))
        #expect(state.isVisible)
        state.update(at: .seconds(2))
        #expect(!state.isVisible)
    }

    @Test("New activity replaces the pending deadline")
    func repeatedActivity() {
        var state = WindowControlVisibilityState()
        state.recordPointerActivity(at: .zero)
        state.recordPointerActivity(at: .seconds(1))
        state.update(at: .seconds(2))
        #expect(state.isVisible)
        state.update(at: .seconds(3))
        #expect(!state.isVisible)
    }

    @Test("Hover keeps controls visible and leaving restarts the deadline")
    func controlHover() {
        var state = WindowControlVisibilityState()
        state.recordPointerActivity(at: .zero)
        state.setPointerOverControl(true, at: .seconds(1))
        state.update(at: .seconds(5))
        #expect(state.isVisible)
        #expect(state.nextHideDeadline == nil)

        state.setPointerOverControl(false, at: .seconds(5))
        #expect(state.nextHideDeadline == .seconds(7))
        state.update(at: .seconds(7))
        #expect(!state.isVisible)
    }

    @Test("Pointer exit clears control hover and teardown resets state")
    func exitAndReset() {
        var state = WindowControlVisibilityState()
        state.recordPointerActivity(at: .zero)
        state.setPointerOverControl(true, at: .seconds(1))
        state.pointerExitedWindow(at: .seconds(2))
        #expect(state.nextHideDeadline == .seconds(4))
        state.update(at: .seconds(4))
        #expect(!state.isVisible)

        state.recordPointerActivity(at: .seconds(5))
        state.reset()
        #expect(state == WindowControlVisibilityState())
    }

    @Test("Hover activity, control re-entry, and idle or hidden exits behave cleanly")
    func hoverActivityReentryAndHiddenExits() {
        var state = WindowControlVisibilityState()
        state.update(at: .seconds(10))
        state.pointerExitedWindow(at: .seconds(11))
        #expect(!state.isVisible && state.nextHideDeadline == nil)

        state.setPointerOverControl(true, at: .seconds(1))
        state.recordPointerActivity(at: .seconds(1.5))
        #expect(state.isVisible && state.nextHideDeadline == nil)
        state.setPointerOverControl(false, at: .seconds(2))
        #expect(state.nextHideDeadline == .seconds(4))
        state.setPointerOverControl(true, at: .seconds(3.5))
        state.update(at: .seconds(10))
        #expect(state.isVisible && state.nextHideDeadline == nil)

        state.reset()
        state.recordPointerActivity(at: .zero)
        state.pointerExitedWindow(at: .seconds(1.5))
        #expect(state.isVisible && state.nextHideDeadline == .seconds(3.5))
        state.update(at: .seconds(3.499))
        #expect(state.isVisible)
        state.update(at: .seconds(3.5))
        #expect(!state.isVisible && state.nextHideDeadline == nil)
        state.pointerExitedWindow(at: .seconds(5))
        #expect(!state.isVisible && state.nextHideDeadline == nil)
    }
}
