import SwiftUI

struct LocalDataResetView: View {
    @Environment(\.appEnvironment) private var environment
    @Environment(RemovalUndoCenter.self) private var undoCenter
    @Environment(\.dismiss) private var dismiss
    @State private var confirmation = ""
    @State private var confirm = false
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        Form {
            Section {
                Label("This cannot be undone", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
                Text("Deletes all active food, storage and compartments, removal history, barcode cache and local app preferences. Files you previously exported are not deleted. System permission settings are not changed.")
                NavigationLink("Save a backup first") { LocalBackupView() }
            }
            Section {
                TextField("Type DELETE", text: $confirmation)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("delete-all-confirmation-field")
                Button("Delete all app data", role: .destructive) { confirm = true }
                    .disabled(confirmation != "DELETE" || environment == nil || busy)
                    .accessibilityIdentifier("delete-all-data-button")
            }
        }
        .navigationTitle("Delete all data")
        .interactiveDismissDisabled(busy)
        .navigationBarBackButtonHidden(busy)
        .confirmationDialog("Permanently delete all app data?", isPresented: $confirm, titleVisibility: .visible) {
            Button("Yes, permanently delete", role: .destructive) {
                Task { await delete() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This is not a storage move or a history reset. All local inventory and stored data will be removed.")
        }
        .alert("Data could not be deleted", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func delete() async {
        guard let environment, !busy else { return }
        busy = true
        defer { busy = false }
        do {
            guard try LocalDataResetStore(container: environment.container).reset(confirmation: confirmation) else { return }
            // Preferences change only after a successful durable database save.
            undoCenter.clear()
            await environment.notificationCoordinator.disableDailySummary()
            for key in [UseSettingsKeys.onlineProductLookupEnabled,
                        NotificationSettingsKeys.dailyReminderTimeMinutes,
                        LocalSetupPreferences.completedKey, LocalSetupPreferences.initialsKey,
                        RecipeRecency.key, GroceryRecentDestinations.defaultsKey] {
                environment.defaults.removeObject(forKey: key)
            }
            dismiss()
        } catch {
            self.error = error as? LocalArchiveError == .writeFailed
                ? "The data reset could not be saved. Nothing was deleted."
                : error.localizedDescription
        }
    }
}
