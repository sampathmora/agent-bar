import SwiftUI
import LookoutCore

struct ApprovalQueueView: View {
    @EnvironmentObject private var model: AppModel
    let sessions: [AgentSession]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                Text("Permission queue")
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Text("\(sessions.count)")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.orange)
            }
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(sessions) { session in
                        ApprovalCard(session: session)
                    }
                }
            }
            .frame(height: LookoutTheme.approvalQueueMaxHeight)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.orange.opacity(0.07))
    }
}

struct ApprovalCard: View {
    @EnvironmentObject private var model: AppModel
    let session: AgentSession

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                AgentChip(kind: session.agentKind)
                Text(session.projectName)
                    .font(.system(size: 12, weight: .medium))
                if let branch = session.gitBranch {
                    Text(branch)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if let approval = session.pendingApproval {
                    RiskBadge(risk: approval.risk)
                }
            }
            if let approval = session.pendingApproval {
                Text(approval.toolName)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text(approval.preview)
                    .font(.system(size: 12, design: .monospaced))
                    .textSelection(.enabled)
                    .lineLimit(2)
                    .padding(6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            HStack(spacing: 6) {
                Image(systemName: "folder")
                    .font(.system(size: 10))
                Text(session.workingDirectory)
                    .font(.system(size: 10, design: .monospaced))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                Button("Approve") { model.approve(session) }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .controlSize(.small)
                Button("Deny") { model.deny(session) }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                Button("Open Terminal") { model.openTerminal(session) }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                Spacer()
                if session.pendingApproval?.hookAttached == false {
                    Text("Open Terminal to respond")
                        .font(.system(size: 9))
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
