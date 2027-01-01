import Foundation
import SwiftUI

public struct OfflineHelpPage: Codable, Identifiable, Sendable {
    public let id: String
    public let order: Int
    public let title: String
    public let screen: String
    public let tab: String
    public let file: String
    public let keywords: [String]
    public let summary: String
    public let interactiveCount: Int
    public let informativeCount: Int
}

public struct OfflineHelpElement: Codable, Identifiable, Sendable {
    public let id: String
    public let pageId: String
    public let tab: String
    public let kind: String
    public let name: String
    public let detail: String
}

public struct OfflineHelpIndex: Codable, Sendable {
    public let schemaVersion: String
    public let appName: String
    public let pages: [OfflineHelpPage]
    public let elements: [OfflineHelpElement]

    public static func loadBundled() -> OfflineHelpIndex? {
        guard let url = Bundle.main.url(forResource: "help_index", withExtension: "json"),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return try? JSONDecoder().decode(OfflineHelpIndex.self, from: data)
    }
}

/// Offline, context-aware Help Viewer bundled inside `PointCloudScanner` using the exact same
/// `help_index.json` that powers the external GitHub Pages documentation website.
public struct FieldHelpSheetView: View {
    @Environment(\.dismiss) private var dismiss
    public let initialTabFilter: String?

    @State private var index: OfflineHelpIndex? = OfflineHelpIndex.loadBundled()
    @State private var searchText = ""
    @State private var selectedTabFilter: String

    public init(initialTabFilter: String? = nil) {
        self.initialTabFilter = initialTabFilter
        _selectedTabFilter = State(initialValue: initialTabFilter ?? "all")
    }

    private var filteredPages: [OfflineHelpPage] {
        guard let index else { return [] }
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return index.pages.filter { page in
            let matchesTab = selectedTabFilter == "all" || page.tab == selectedTabFilter
            guard matchesTab else { return false }
            guard !q.isEmpty else { return true }
            return page.title.lowercased().contains(q)
                || page.summary.lowercased().contains(q)
                || page.keywords.contains { $0.lowercased().contains(q) }
        }
    }

    private var filteredElements: [OfflineHelpElement] {
        guard let index else { return [] }
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return index.elements.filter { elem in
            let matchesTab = selectedTabFilter == "all" || elem.tab == selectedTabFilter
            guard matchesTab else { return false }
            guard !q.isEmpty else { return true }
            return elem.name.lowercased().contains(q) || elem.detail.lowercased().contains(q)
        }
    }

    public var body: some View {
        NavigationStack {
            List {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach([
                                ("all", "All"),
                                ("hygiene", "Hygiene"),
                                ("datum", "Datum"),
                                ("model", "Model"),
                                ("verify", "Verify"),
                                ("deliver", "Deliver"),
                                ("faq", "FAQ"),
                            ], id: \.0) { tag, title in
                                Button(title) {
                                    selectedTabFilter = tag
                                }
                                .font(.caption.bold())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    selectedTabFilter == tag ? Color.accentColor : Color(.tertiarySystemFill),
                                    in: Capsule()
                                )
                                .foregroundStyle(selectedTabFilter == tag ? .white : .primary)
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }

                if !filteredPages.isEmpty {
                    Section("Guides (\(filteredPages.count))") {
                        ForEach(filteredPages) { page in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(page.title)
                                    .font(.subheadline.weight(.semibold))
                                Text(page.summary)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                if page.interactiveCount > 0 || page.informativeCount > 0 {
                                    Text("\(page.interactiveCount) interactive · \(page.informativeCount) informative")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.tint)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                if !filteredElements.isEmpty {
                    Section("UI Controls & Indicators (\(filteredElements.count))") {
                        ForEach(filteredElements) { elem in
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(elem.kind == "interactive" ? "Control" : "Info")
                                        .font(.system(size: 9, weight: .bold))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(
                                            (elem.kind == "interactive" ? Color.accentColor : Color.green).opacity(0.18),
                                            in: Capsule()
                                        )
                                        .foregroundStyle(elem.kind == "interactive" ? Color.accentColor : .green)
                                    Text(elem.name)
                                        .font(.caption.bold())
                                }
                                Text(elem.detail)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Search buttons, RMS, LOA, IFC4, FAQ…")
            .navigationTitle("Field Help (Offline)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
