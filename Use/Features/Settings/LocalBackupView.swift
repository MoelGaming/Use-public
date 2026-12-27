import SwiftUI
import UniformTypeIdentifiers

/// A document picker only; no automatic upload, sharing or network.
struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents,
              data.count <= LocalArchiveCodec.maximumFileBytes else {
            throw LocalArchiveError.fileTooLarge
        }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct LocalBackupView: View {
    @Environment(\.appEnvironment) private var environment
    @State private var includeHistory = false
    @State private var document: BackupDocument?
    @State private var exporting = false
    @State private var importing = false
    @State private var preview: LocalArchivePreview?
    @State private var restoreAllowed = false
    @State private var confirmRestore = false
    @State private var message: String?

    var body: some View {
        List {
            Section {
                Toggle("Include removal history", isOn: $includeHistory)
                Button("Save backup to Files", action: prepareExport)
                    .disabled(environment == nil)
                    .accessibilityIdentifier("backup-export-button")
            } header: {
                Text("Export")
            } footer: {
                Text("Includes storage layouts and active food, including private notes. History is optional. Barcode cache, account information and settings are not included. Choose where to save the JSON yourself; Use never automatically uploads it.")
            }
            Section {
                Button("Choose backup to restore") { importing = true }
                    .disabled(environment == nil)
                    .accessibilityIdentifier("backup-import-button")
                if let preview {
                    let summary = preview.summary
                    LabeledContent("Backup date") { Text(summary.exportedAt.formatted()) }
                    LabeledContent("Storage units", value: String(summary.units))
                    LabeledContent("Compartments", value: String(summary.compartments))
                    LabeledContent("Active items", value: String(summary.activeItems))
                    LabeledContent("History") {
                        Text(summary.includesHistory ? String(summary.historyEvents) : "Not included")
                    }
                    if !restoreAllowed {
                        Text("Restore is available only when inventory, storage and history are empty. Your existing data will not be replaced.")
                            .foregroundStyle(UseColor.textSecondary)
                    }
                    Button("Restore this backup") { confirmRestore = true }
                        .disabled(!restoreAllowed)
                        .accessibilityIdentifier("backup-preview-restore-button")
                    Button("Cancel preview") { self.preview = nil; restoreAllowed = false }
                }
            } header: {
                Text("Restore")
            } footer: {
                Text("Selecting a file validates it and shows a preview. Nothing changes until you confirm. Backups are never merged into existing data.")
            }
        }
        .navigationTitle("Local backup")
        .fileExporter(isPresented: $exporting, document: document, contentType: .json,
                      defaultFilename: "Use-backup") { result in
            document = nil
            switch result {
            case .success: message = "Backup saved."
            case .failure(let error): message = error.localizedDescription
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            preview = nil
            restoreAllowed = false
            do {
                guard let environment else { throw LocalArchiveError.unsavedChanges }
                let selected = try result.get()
                let validated = try LocalArchiveStore.previewFile(selected)
                restoreAllowed = try LocalArchiveStore(container: environment.container).canRestoreIntoCurrentStore()
                preview = validated
            } catch {
                message = error.localizedDescription
            }
        }
        .confirmationDialog("Restore into empty storage?", isPresented: $confirmRestore, titleVisibility: .visible) {
            Button("Restore backup") { restore() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The validated backup will be copied into this app. Existing cache and app preferences will be kept.")
        }
        .alert("Local backup", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) { message = nil }
        } message: {
            Text(message ?? "")
        }
    }

    private func prepareExport() {
        guard let environment else { return }
        do {
            document = BackupDocument(data: try LocalArchiveStore(container: environment.container)
                .export(includeHistory: includeHistory, now: environment.clock.now()))
            exporting = true
        } catch {
            message = error.localizedDescription
        }
    }

    private func restore() {
        guard let environment, let preview else { return }
        do {
            let store = LocalArchiveStore(container: environment.container)
            if let result = try store.restore(preview, decision: .restoreIntoEmptyStore) {
                self.preview = nil
                restoreAllowed = false
                message = "Restored \(result.activeItems) active items and \(result.units) storage units."
                Task { await environment.notificationCoordinator.refreshAfterInventoryChange() }
            }
        } catch {
            message = error.localizedDescription
            restoreAllowed = (try? LocalArchiveStore(container: environment.container).canRestoreIntoCurrentStore()) ?? false
        }
    }
}
