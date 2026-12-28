import SwiftUI

struct GATIVXVisualExplanation: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let badge: String
    let metricValue: String
    let summary: String
    let details: [String]
}

/// Wraps any visual-first widget (progress ring, bar chart, flow timeline) so
/// tapping it opens the detailed written explanation on demand.
struct GATIVXExplainableVisual<Content: View>: View {
    let explanation: GATIVXVisualExplanation
    let accent: Color
    var accessibilityIdentifier: String? = nil
    @ViewBuilder let content: () -> Content
    @State private var isShowingDetails = false

    var body: some View {
        Button {
            isShowingDetails = true
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                content()
                HStack(spacing: 5) {
                    Image(systemName: "info.circle")
                    Text("Tap visual for details")
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.bold))
                }
                .font(.caption2.weight(.semibold))
                .foregroundStyle(accent)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .modifier(OptionalAccessibilityIDModifier(identifier: accessibilityIdentifier))
        .sheet(isPresented: $isShowingDetails) {
            GATIVXVisualExplanationSheet(explanation: explanation, accent: accent)
        }
    }
}

private struct OptionalAccessibilityIDModifier: ViewModifier {
    let identifier: String?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let identifier, !identifier.isEmpty {
            content.accessibilityIdentifier(identifier)
        } else {
            content
        }
    }
}

struct GATIVXVisualExplanationSheet: View {
    let explanation: GATIVXVisualExplanation
    let accent: Color
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text(explanation.badge.uppercased())
                            .font(.caption2.weight(.black))
                            .tracking(0.8)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(accent.opacity(0.16), in: Capsule())
                            .foregroundStyle(accent)
                        Spacer()
                    }

                    Text(explanation.title)
                        .font(.title2.weight(.bold))

                    Text(explanation.metricValue)
                        .font(.system(size: 32, weight: .black, design: .rounded))
                        .foregroundStyle(accent)

                    Text(explanation.summary)
                        .font(.body)
                        .foregroundStyle(.primary)

                    if !explanation.details.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("HOW THIS WORKS")
                                .font(.caption.weight(.heavy))
                                .tracking(0.7)
                                .foregroundStyle(.secondary)
                            ForEach(explanation.details, id: \.self) { line in
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(accent)
                                        .padding(.top, 3)
                                    Text(line)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
                    }
                }
                .padding(20)
            }
            .navigationTitle("Visual Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct GATIVXProgressRing: View {
    let progress: Double
    let tint: Color
    var lineWidth: CGFloat = 10
    let centerValue: String
    let centerLabel: String

    private var clampedProgress: Double {
        min(max(progress.isFinite ? progress : 0, 0), 1)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.16), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: clampedProgress)
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 2) {
                Text(centerValue)
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(centerLabel)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(6)
        }
    }
}

struct GATIVXBarChart: View {
    struct BarItem: Identifiable {
        let id: String
        let label: String
        let value: Double
        let formattedValue: String
        let isHighlighted: Bool
    }

    let items: [BarItem]
    let tint: Color
    let emptyMessage: String

    private var maxValue: Double {
        max(items.map(\.value).max() ?? 0, 1)
    }

    var body: some View {
        if items.isEmpty || items.allSatisfy({ $0.value <= 0 }) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(0..<5, id: \.self) { index in
                        RoundedRectangle(cornerRadius: 6)
                            .fill(tint.opacity(0.12))
                            .frame(maxWidth: .infinity)
                            .frame(height: CGFloat(14 + index * 4))
                    }
                }
                .frame(height: 54, alignment: .bottom)
                Text(emptyMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } else {
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(items) { item in
                    VStack(spacing: 4) {
                        Text(item.formattedValue)
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(item.isHighlighted ? tint : tint.opacity(0.55))
                            .frame(
                                maxWidth: .infinity,
                                minHeight: 8,
                                maxHeight: max(8, CGFloat(item.value / maxValue) * 68)
                            )
                        Text(item.label)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity, alignment: .bottom)
                }
            }
            .frame(height: 108, alignment: .bottom)
        }
    }
}

struct GATIVXFlowTimeline: View {
    enum NodeStatus {
        case completed
        case active
        case pending
        case unavailable
    }

    struct FlowNode: Identifiable {
        let id: String
        let step: String
        let title: String
        let subtitle: String
        let status: NodeStatus
    }

    let nodes: [FlowNode]
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(nodes.enumerated()), id: \.element.id) { index, node in
                HStack(alignment: .top, spacing: 12) {
                    VStack(spacing: 0) {
                        Circle()
                            .fill(color(for: node.status))
                            .frame(width: 22, height: 22)
                            .overlay {
                                Text(node.step)
                                    .font(.caption2.weight(.black))
                                    .foregroundStyle(node.status == .pending ? Color.primary : Color.black)
                            }
                        if index < nodes.count - 1 {
                            Rectangle()
                                .fill(accent.opacity(0.28))
                                .frame(width: 2, height: 24)
                        }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(node.title)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.primary)
                        Text(node.subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.bottom, index < nodes.count - 1 ? 10 : 0)
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private func color(for status: NodeStatus) -> Color {
        switch status {
        case .completed: return .green
        case .active: return accent
        case .pending: return Color.secondary.opacity(0.22)
        case .unavailable: return .orange
        }
    }
}
