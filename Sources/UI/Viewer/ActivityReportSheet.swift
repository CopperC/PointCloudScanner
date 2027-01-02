import SwiftUI

public struct ActivityReportMetric: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public let label: String
    public let value: String

    public init(label: String, value: String) {
        self.label = label
        self.value = value
    }
}

public enum ActivityReportOutcome: String, Equatable, Sendable {
    case completed = "Completed"
    case noChange = "No Change Needed"
    case attention = "Review Recommended"
}

public struct ActivityReport: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public let title: String
    public let subtitle: String
    public let icon: String
    public let outcome: ActivityReportOutcome
    public let metrics: [ActivityReportMetric]
    public let details: [String]
    public let nextStep: String?
    public let timestamp: Date

    public init(
        title: String,
        subtitle: String,
        icon: String,
        outcome: ActivityReportOutcome = .completed,
        metrics: [ActivityReportMetric] = [],
        details: [String] = [],
        nextStep: String? = nil,
        timestamp: Date = Date()
    ) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.outcome = outcome
        self.metrics = metrics
        self.details = details
        self.nextStep = nextStep
        self.timestamp = timestamp
    }
}

/// Reusable result modal displayed after automated actions (Auto-Cleanup, Submap Stitch,
/// Scan-to-IFC ICP Align, Auto-Classify, Phase E Snaps, LOA QA, Metric Orthophotos).
public struct ActivityReportSheet: View {
    @Environment(\.dismiss) private var dismiss
    public let report: ActivityReport

    public init(report: ActivityReport) {
        self.report = report
    }

    private var outcomeColor: Color {
        switch report.outcome {
        case .completed: FieldPalette.laserEmerald
        case .noChange: .secondary
        case .attention: FieldPalette.safetyVermilion
        }
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        Image(systemName: report.icon)
                            .font(.title2)
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(outcomeColor.gradient, in: RoundedRectangle(cornerRadius: 12))

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(report.title)
                                    .font(.headline)
                                    .lineLimit(2)
                                Spacer(minLength: 4)
                                Text(report.outcome.rawValue)
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(outcomeColor.opacity(0.18), in: Capsule())
                                    .foregroundStyle(outcomeColor)
                            }
                            Text(report.subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if !report.metrics.isEmpty {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            ForEach(report.metrics) { metric in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(metric.label)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                    Text(metric.value)
                                        .font(.subheadline.bold().monospacedDigit())
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.75)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                                .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
                            }
                        }
                    }

                    if !report.details.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Activities Completed")
                                .font(.caption.bold())
                                .foregroundStyle(.secondary)
                            ForEach(Array(report.details.enumerated()), id: \.offset) { _, line in
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(outcomeColor)
                                        .padding(.top, 2)
                                    Text(line)
                                        .font(.caption)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
                    }

                    if let nextStep = report.nextStep {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "arrow.right.circle.fill")
                                .foregroundStyle(Color.accentColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Recommended Next Step")
                                    .font(.caption2.bold())
                                    .foregroundStyle(.secondary)
                                Text(nextStep)
                                    .font(.caption)
                            }
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
                    }
                }
                .padding()
            }
            .navigationTitle("Activity Report")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .bold()
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
