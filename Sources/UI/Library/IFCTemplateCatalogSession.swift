import Foundation
import Observation

/// App-wide `@Observable` catalog for reusable contracted `IFCSchemaTemplate` standards.
/// Decoupled from per-scan document sessions so field teams can load or author templates
/// before capturing any scan and share templates across multiple open scan documents.
@MainActor
@Observable
public final class IFCTemplateCatalogSession {
    public let store: ScanBundleStore
    public var templates: [IFCSchemaTemplate] = []
    public var activeTemplateID: UUID?
    public var onFeedback: ((_ status: String?, _ error: String?) -> Void)?

    public init(store: ScanBundleStore) {
        self.store = store
        reload()
    }

    public var activeTemplate: IFCSchemaTemplate? {
        guard let id = activeTemplateID else { return nil }
        return templates.first { $0.id == id }
    }

    public func reload() {
        templates = store.loadIFCTemplates()
        activeTemplateID = store.loadActiveIFCTemplateID()
    }

    @discardableResult
    public func importTemplate(from url: URL) -> IFCSchemaTemplate? {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }
        do {
            let template = try IFCSchemaTemplateImporter.importTemplate(from: url)
            try store.saveIFCTemplate(template)
            templates = store.loadIFCTemplates()
            setActiveTemplate(id: template.id)
            onFeedback?("Imported template '\(template.name)' (\(template.propertyRules.count) rules)", nil)
            return template
        } catch {
            onFeedback?(nil, error.localizedDescription)
            return nil
        }
    }

    public func registerImportedTemplate(_ template: IFCSchemaTemplate, makeActive: Bool = true) throws {
        try store.saveIFCTemplate(template)
        if !templates.contains(where: { $0.id == template.id }) {
            templates.insert(template, at: 0)
        } else {
            templates = store.loadIFCTemplates()
        }
        if makeActive {
            activeTemplateID = template.id
            try store.saveActiveIFCTemplateID(template.id)
        }
    }

    public func saveTemplate(_ template: IFCSchemaTemplate) {
        do {
            try store.saveIFCTemplate(template)
            templates = store.loadIFCTemplates()
            onFeedback?("Saved IFC template '\(template.name)'", nil)
        } catch {
            onFeedback?(nil, error.localizedDescription)
        }
    }

    public func deleteTemplate(id: UUID) {
        do {
            try store.deleteIFCTemplate(id: id)
            templates.removeAll { $0.id == id }
            if activeTemplateID == id {
                setActiveTemplate(id: nil)
            }
        } catch {
            onFeedback?(nil, error.localizedDescription)
        }
    }

    public func setActiveTemplate(id: UUID?) {
        activeTemplateID = id
        do {
            try store.saveActiveIFCTemplateID(id)
        } catch {
            onFeedback?(nil, error.localizedDescription)
        }
    }
}
