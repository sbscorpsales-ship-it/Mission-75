import XCTest
@testable import GATIVX

final class GATIVXIkigaiDiscoveryTests: XCTestCase {
    func testFourCirclesArePresentedAsDistinctMemberOwnedAreas() {
        XCTAssertEqual(GATIVXIkigaiCircle.Area.allCases.count, 4)
        XCTAssertEqual(
            GATIVXIkigaiCircle.Area.allCases.map(\.rawValue),
            ["What I love", "What I am good at", "What the world needs", "What can sustain me"]
        )
        XCTAssertTrue(GATIVXIkigaiCircle.Area.allCases.allSatisfy { !$0.prompt.isEmpty })
    }

    func testFiveDiscoveryDimensionsAreStoredSeparately() {
        let discovery = GATIVXIkigaiDiscovery(
            why: "Be present for my family",
            what: "Build a healthier routine",
            when: "Over the next 90 days",
            whereContext: "At home and in my community",
            how: "Walking with a friend"
        )

        XCTAssertEqual(discovery.why, "Be present for my family")
        XCTAssertEqual(discovery.what, "Build a healthier routine")
        XCTAssertEqual(discovery.when, "Over the next 90 days")
        XCTAssertEqual(discovery.whereContext, "At home and in my community")
        XCTAssertEqual(discovery.how, "Walking with a friend")
        XCTAssertTrue(discovery.discoveryIsStarted)
    }

    func testPurposeReviewRequiresAllFourCirclesAndCoreWhyWhat() {
        var discovery = GATIVXIkigaiDiscovery(why: "Help my family", what: "Improve my health")
        XCTAssertFalse(discovery.isReadyForPurposeReview)

        for area in GATIVXIkigaiCircle.Area.allCases {
            discovery.setReflection(GATIVXIkigaiCircle(area: area, reflections: ["Member-authored reflection"]))
        }

        XCTAssertTrue(discovery.isReadyForPurposeReview)
        XCTAssertEqual(discovery.circles.map(\.area), GATIVXIkigaiCircle.Area.allCases)
    }

    func testCircleEditsReplaceOnlyTheirOwnReflection() {
        var discovery = GATIVXIkigaiDiscovery()
        discovery.setReflection(GATIVXIkigaiCircle(area: .love, reflections: ["Family"]))
        discovery.setReflection(GATIVXIkigaiCircle(area: .strengths, reflections: ["Teaching"]))
        discovery.setReflection(GATIVXIkigaiCircle(area: .love, reflections: ["Learning", "Helping"]))

        XCTAssertEqual(discovery.reflection(for: .love).reflections, ["Learning", "Helping"])
        XCTAssertEqual(discovery.reflection(for: .strengths).reflections, ["Teaching"])
    }

    func testGuruPurposeRemainsDraftUntilMemberAcceptsIt() {
        var discovery = GATIVXIkigaiDiscovery(candidatePurpose: "Help people learn with confidence")
        XCTAssertEqual(discovery.purposeDecision, .draft)
        discovery.purposeDecision = .accepted
        XCTAssertEqual(discovery.purposeDecision, .accepted)
    }

    func testPriorityBucketsExplainAndPreserveTheImmediateAction() {
        let urgent = GATIVXIkigaiDiscovery.Action(
            title: "Call the clinic",
            reason: "Appointment deadline is today",
            priority: .urgent
        )
        let immediate = GATIVXIkigaiDiscovery.Action(
            title: "Take a 10-minute walk",
            reason: "A manageable first step toward my health goal",
            priority: .doNow
        )
        let discovery = GATIVXIkigaiDiscovery(actions: [urgent, immediate])

        XCTAssertEqual(discovery.openActions.count, 2)
        XCTAssertEqual(discovery.immediateAction?.title, "Take a 10-minute walk")
        XCTAssertEqual(discovery.actions.first?.priority.title, "URGENT")
        XCTAssertEqual(GATIVXIkigaiDiscovery.Priority.allCases.count, 5)
    }
}
