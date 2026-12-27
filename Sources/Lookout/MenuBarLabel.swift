import SwiftUI
import LookoutCore

struct MenuBarLabel: View {
    let counts: GlanceableCounts

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: counts.needsAttention ? "binoculars.fill" : "binoculars")
                .symbolRenderingMode(.hierarchical)
            if counts.needsAttention {
                Circle()
                    .fill(Color.orange)
                    .frame(width: 7, height: 7)
            }
            if counts.liveCount > 0 {
                Text("\(counts.liveCount)")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            }
        }
        .opacity(counts.isClear ? 0.72 : 1)
        .help(helpText)
    }

    private var helpText: String {
        if counts.waiting > 0 {
            return "Lookout — \(counts.waiting) waiting for approval"
        }
        if counts.running > 0 {
            return "Lookout — \(counts.running) running"
        }
        return "Lookout — idle"
    }
}
