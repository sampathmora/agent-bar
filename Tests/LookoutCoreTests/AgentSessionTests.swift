import XCTest
@testable import LookoutCore

final class AgentSessionTests: XCTestCase {
    func testApprovalRequestMovesSessionToWaiting() throws {
        var session = sample(status: .running)
        let approval = PendingApproval(id: "req-1", toolName: "Bash", preview: "swift test", risk: .shell)
        try session.apply(.requestedApproval(approval), at: Date(timeIntervalSince1970: 100))
        XCTAssertEqual(session.status, .waitingForApproval)
        XCTAssertEqual(session.pendingApproval?.id, "req-1")
        XCTAssertTrue(session.isWaitingForApproval)
    }

    func testAllowResumesRunningAndClearsApproval() throws {
        var session = sample(status: .waitingForApproval)
        session.pendingApproval = PendingApproval(toolName: "Edit", preview: "A.swift", risk: .write)
        try session.apply(.resolvedApproval(.allow), at: Date(timeIntervalSince1970: 200))
        XCTAssertEqual(session.status, .running)
        XCTAssertNil(session.pendingApproval)
        XCTAssertEqual(session.summary, "Approved — continuing")
    }

    func testDenyKeepsSessionRunningWithoutPendingApproval() throws {
        var session = sample(status: .waitingForApproval)
        session.pendingApproval = PendingApproval(toolName: "Bash", preview: "rm -rf dist", risk: .shell)
        try session.apply(.resolvedApproval(.deny))
        XCTAssertEqual(session.status, .running)
        XCTAssertNil(session.pendingApproval)
    }

    func testResolveWithoutApprovalThrows() {
        var session = sample(status: .running)
        XCTAssertThrowsError(try session.apply(.resolvedApproval(.allow))) { error in
            XCTAssertEqual(error as? SessionTransitionError, .approvalMissing)
        }
    }

    func testFinishedSessionRejectsRunningTransition() throws {
        var session = sample(status: .running)
        try session.apply(.finished(summary: "Done"))
        XCTAssertEqual(session.status, .done)
        XCTAssertThrowsError(try session.apply(.markedRunning(summary: "again"))) { error in
            XCTAssertEqual(error as? SessionTransitionError, .alreadyFinished)
        }
    }

    func testWaitingSessionsArePinnedFirstThenRunningThenRecentlyDone() {
        let now = Date()
        let done = sample(id: "done", status: .done, updatedAt: now)
        let running = sample(id: "running", status: .running, updatedAt: now.addingTimeInterval(-10))
        var waiting = sample(id: "waiting", status: .waitingForApproval, updatedAt: now.addingTimeInterval(-30))
        waitingWithApproval(&waiting)

        let sorted = SessionOrdering.sorted([done, running, waiting])
        XCTAssertEqual(sorted.map(\.id), ["waiting", "running", "done"])
    }

    func testGroupingKeepsWaitingRunningAndDoneBuckets() {
        var waiting = sample(id: "w", status: .waitingForApproval)
        waitingWithApproval(&waiting)
        let running = sample(id: "r", status: .running)
        let done = sample(id: "d", status: .done)
        let groups = SessionOrdering.grouped([done, running, waiting])
        XCTAssertEqual(groups.map(\.0), [.waitingForApproval, .running, .done])
        XCTAssertEqual(groups[0].1.map(\.id), ["w"])
    }

    func testFilterByAgentAndStatus() {
        let claude = sample(id: "c", kind: .claudeCode, status: .running)
        let codex = sample(id: "x", kind: .codex, status: .running)
        var waiting = sample(id: "w", kind: .claudeCode, status: .waitingForApproval)
        waitingWithApproval(&waiting)
        let filtered = SessionOrdering.visible(
            [claude, codex, waiting],
            filter: SessionFilter(agent: .claudeCode, status: .running)
        )
        XCTAssertEqual(filtered.map(\.id), ["c"])
    }

    func testApprovalQueueOnlyIncludesWaitingSessionsWithPreview() {
        var waiting = sample(id: "w", status: .waitingForApproval)
        waitingWithApproval(&waiting)
        let running = sample(id: "r", status: .running)
        XCTAssertEqual(SessionOrdering.approvalQueue([running, waiting]).map(\.id), ["w"])
    }

    func testGlanceableCounts() {
        var waiting = sample(id: "w", status: .waitingForApproval)
        waitingWithApproval(&waiting)
        let counts = SessionOrdering.glanceableCounts([
            waiting,
            sample(id: "r", status: .running),
            sample(id: "i", status: .idle),
            sample(id: "d", status: .done)
        ])
        XCTAssertEqual(counts.waiting, 1)
        XCTAssertEqual(counts.running, 1)
        XCTAssertTrue(counts.needsAttention)
        XCTAssertEqual(counts.liveCount, 2)
    }

    private func sample(
        id: String = "s1",
        kind: AgentKind = .claudeCode,
        status: SessionStatus,
        updatedAt: Date = Date()
    ) -> AgentSession {
        AgentSession(
            id: id,
            agentKind: kind,
            status: status,
            projectName: "lookout",
            workingDirectory: "/tmp/lookout",
            gitBranch: "main",
            summary: "Working",
            startedAt: updatedAt.addingTimeInterval(-60),
            updatedAt: updatedAt
        )
    }

    private func waitingWithApproval(_ session: inout AgentSession) {
        session.pendingApproval = PendingApproval(toolName: "Bash", preview: "ls", risk: .shell)
    }
}
