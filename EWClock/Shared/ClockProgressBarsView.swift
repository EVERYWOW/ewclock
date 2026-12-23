import SwiftUI

struct ClockProgressBarsView: View {
    var body: some View {
        TimelineView(.animation) { timeline in
            let progress = ClockProgress(date: timeline.date)

            Canvas { context, size in
                let layout = ClockProgressLayout(
                    availableSize: size,
                    hourFraction: progress.hourFraction,
                    minuteFraction: progress.minuteFraction
                )
                context.fill(
                    Path(layout.topFrame),
                    with: .color(.white)
                )
                context.fill(
                    Path(layout.bottomFrame),
                    with: .color(.white)
                )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
