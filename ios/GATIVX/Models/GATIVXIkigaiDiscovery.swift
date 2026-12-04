import Foundation

/// Member-authored content for one of the four areas in the GATIVX Ikigai reflection.
struct GATIVXIkigaiCircle: Codable, Equatable, Identifiable {
    enum Area: String, Codable, CaseIterable, Identifiable {
        case love = "What I love"
        case strengths = "What I am good at"
        case worldNeeds = "What the world needs"
        case sustainability = "What can sustain me"

        var id: String { rawValue }

        var prompt: String {
            switch self {
            case .love: return "What gives you energy, meaning or fulfilment?"
            case .strengths: return "What skills, strengths or experience can you contribute?"
            case .worldNeeds: return "Who would you like to help, and what need or problem matters to you?"
            case .sustainability: return "What work, opportunity, income or support could make this sustainable?"
            }
        }
    }

    let area: Area
    var reflections: [String]

    var id: Area { area }

    var hasContent: Bool {
        reflections.contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    var summary: String {
        reflections
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }
}

/// A member-owned discovery record. Guru's purpose statement is only a proposal
/// until the member explicitly accepts or edits it.
struct GATIVXIkigaiDiscovery: Codable, Equatable {
    enum PurposeDecision: String, Codable {
        case draft
        case accepted
        case edited
        case rejected
    }

    enum Priority: String, Codable, CaseIterable, Identifiable {
        case urgent
        case important
        case doNow
        case plan
        case deferOrDelegate

        var id: String { rawValue }

        var title: String {
            switch self {
            case .urgent: return "URGENT"
            case .important: return "IMPORTANT"
            case .doNow: return "DO NOW"
            case .plan: return "PLAN"
            case .deferOrDelegate: return "DEFER / DELEGATE"
            }
        }
    }

    struct Action: Codable, Equatable, Identifiable {
        var id: UUID
        var title: String
        var reason: String
        var priority: Priority
        var dueDate: Date?
        var isCompleted: Bool

        init(
            id: UUID = UUID(),
            title: String,
            reason: String,
            priority: Priority,
            dueDate: Date? = nil,
            isCompleted: Bool = false
        ) {
            self.id = id
            self.title = title
            self.reason = reason
            self.priority = priority
            self.dueDate = dueDate
            self.isCompleted = isCompleted
        }
    }

    var circles: [GATIVXIkigaiCircle]
    var why: String
    var what: String
    var when: String
    var whereContext: String
    var how: String
    var candidatePurpose: String
    var purposeDecision: PurposeDecision
    var actions: [Action]
    var reviewDate: Date?

    init(
        circles: [GATIVXIkigaiCircle] = GATIVXIkigaiCircle.Area.allCases.map {
            GATIVXIkigaiCircle(area: $0, reflections: [])
        },
        why: String = "",
        what: String = "",
        when: String = "",
        whereContext: String = "",
        how: String = "",
        candidatePurpose: String = "",
        purposeDecision: PurposeDecision = .draft,
        actions: [Action] = [],
        reviewDate: Date? = nil
    ) {
        self.circles = circles
        self.why = why
        self.what = what
        self.when = when
        self.whereContext = whereContext
        self.how = how
        self.candidatePurpose = candidatePurpose
        self.purposeDecision = purposeDecision
        self.actions = actions
        self.reviewDate = reviewDate
    }

    func reflection(for area: GATIVXIkigaiCircle.Area) -> GATIVXIkigaiCircle {
        circles.first(where: { $0.area == area })
            ?? GATIVXIkigaiCircle(area: area, reflections: [])
    }

    mutating func setReflection(_ circle: GATIVXIkigaiCircle) {
        circles.removeAll { $0.area == circle.area }
        circles.append(circle)
        circles.sort { $0.areaIndex < $1.areaIndex }
    }

    var discoveryIsStarted: Bool {
        ![why, what, when, whereContext, how].allSatisfy {
            $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        } || circles.contains(where: \.hasContent)
    }

    var isReadyForPurposeReview: Bool {
        GATIVXIkigaiCircle.Area.allCases.allSatisfy { reflection(for: $0).hasContent }
            && !why.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !what.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var openActions: [Action] {
        actions.filter { !$0.isCompleted }
    }

    var immediateAction: Action? {
        openActions.first(where: { $0.priority == .doNow })
    }
}

private extension GATIVXIkigaiCircle.Area {
    var areaIndex: Int {
        GATIVXIkigaiCircle.Area.allCases.firstIndex(of: self) ?? Int.max
    }
}
