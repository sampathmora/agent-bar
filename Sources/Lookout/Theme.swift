import SwiftUI
import LookoutCore

enum LookoutTheme {
    static let popoverWidth: CGFloat = 420
    static let popoverHeight: CGFloat = 640
    static let approvalQueueMaxHeight: CGFloat = 332

    static func agentColor(_ kind: AgentKind) -> Color {
        switch kind {
        case .claudeCode: return Color(red: 0.85, green: 0.47, blue: 0.28)
        case .codex: return Color(red: 0.16, green: 0.62, blue: 0.56)
        case .copilotCLI: return Color(red: 0.45, green: 0.42, blue: 0.86)
        }
    }

    static func statusColor(_ status: SessionStatus) -> Color {
        switch status {
        case .waitingForApproval: return .orange
        case .running: return .green
        case .done: return .secondary
        case .error: return .red
        case .idle: return .blue
        }
    }

    static func riskColor(_ risk: RiskLevel) -> Color {
        switch risk {
        case .safe: return .secondary
        case .write: return .orange
        case .shell: return .red
        }
    }
}

struct StatusDot: View {
    let status: SessionStatus

    var body: some View {
        Circle()
            .fill(LookoutTheme.statusColor(status))
            .frame(width: 8, height: 8)
            .overlay {
                if status == .running {
                    Circle()
                        .stroke(LookoutTheme.statusColor(status).opacity(0.35), lineWidth: 4)
                }
            }
    }
}

struct RiskBadge: View {
    let risk: RiskLevel

    var body: some View {
        Text(risk.displayName.uppercased())
            .font(.system(size: 9, weight: .bold, design: .rounded))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .foregroundStyle(LookoutTheme.riskColor(risk))
            .background(LookoutTheme.riskColor(risk).opacity(0.14), in: Capsule())
    }
}

struct AgentChip: View {
    let kind: AgentKind

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: kind.symbolName)
            Text(kind.shortName)
        }
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(LookoutTheme.agentColor(kind))
    }
}
