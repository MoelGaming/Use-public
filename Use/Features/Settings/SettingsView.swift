//
//  SettingsView.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import SwiftUI

/// Settings sheet. Implementation 6 adds the daily-summary notification
/// preferences (explanation, time, disable-all, denied state) and history
/// reset; scanning controls arrived with Implementation 5.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.appEnvironment) private var environment
    @AppStorage(UseSettingsKeys.onlineProductLookupEnabled) private var onlineLookupEnabled = false
    @AppStorage(NotificationSettingsKeys.dailyReminderEnabled) private var dailySummaryEnabled = false
    @AppStorage(NotificationSettingsKeys.dailyReminderTimeMinutes) private var reminderMinutes = NotificationSettingsKeys.defaultReminderTimeMinutes
    @AppStorage(LocalSetupPreferences.initialsKey) private var profileInitials = "U"
    @State private var showingSetupGuide = false
    @State private var confirmClearCache = false
    @State private var cacheClearedMessage: String?
    @State private var confirmClearHistory = false
    @State private var historyClearedMessage: String?
    @State private var showReminderExplanation = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Display initials", text: $profileInitials)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("profile-initials-field")
                        .onChange(of: profileInitials) { _, value in
                            let cleaned = LocalSetupPreferences.normalizedInitials(value)
                            if cleaned != value { profileInitials = cleaned }
                        }
                    Button("Open setup guide") { showingSetupGuide = true }
                        .frame(minHeight: UseMetrics.minimumTarget)
                        .accessibilityIdentifier("settings-setup-guide")
                } header: {
                    Text("Local profile")
                } footer: {
                    Text("Optional initials for the Home avatar. Stored locally; no account or sign-in.")
                }
                Section {
                    Toggle("Daily summary", isOn: dailySummaryBinding)
                        .accessibilityIdentifier("daily-summary-toggle")
                    if dailySummaryEnabled {
                        DatePicker(
                            "Reminder time",
                            selection: reminderTimeBinding,
                            displayedComponents: .hourAndMinute
                        )
                        .accessibilityIdentifier("reminder-time-picker")
                    }
                    if isNotificationDenied {
                        LabeledContent("Notifications are off in Settings") {
                            Image(systemName: "exclamationmark.triangle")
                        }
                        Button {
                            openSystemSettings()
                        } label: {
                            Label("Open Settings", systemImage: "gear")
                        }
                        .accessibilityIdentifier("notification-open-settings-button")
                    }
                } header: {
                    Text("Notifications")
                } footer: {
                    Text(
                        "At most one daily summary at your chosen time lists items that need attention. The next 14 daily times are considered; open Use regularly to refresh them. Nothing leaves your device and you can turn it off anytime."
                    )
                }
                Section {
                    Toggle("Online product lookup", isOn: $onlineLookupEnabled)
                        .accessibilityIdentifier("online-lookup-toggle")
                    Label(
                        "When enabled, scanning can send the barcode to a product service. Lookups are optional and never include your inventory.",
                        systemImage: "lock.shield"
                    )
                    .font(UseTypography.supporting)
                    .foregroundStyle(UseColor.textSecondary)
                } header: {
                    Text("Scanning")
                }
                Section {
                    Button("Clear barcode cache", role: .destructive) {
                        confirmClearCache = true
                    }
                    .frame(minHeight: UseMetrics.minimumTarget)
                    .accessibilityIdentifier("clear-barcode-cache-button")
                } footer: {
                    Text("Removes saved product names for scanned barcodes. Your inventory is unaffected.")
                }
                Section("Data") {
                    LabeledContent("Storage management", value: "Storage tab")
                    Button("Clear history", role: .destructive) {
                        confirmClearHistory = true
                    }
                    .frame(minHeight: UseMetrics.minimumTarget)
                    .accessibilityIdentifier("clear-history-button")
                    NavigationLink("Local backup") { LocalBackupView() }
                        .accessibilityIdentifier("settings-local-backup")
                    NavigationLink("Delete all data") { LocalDataResetView() }
                        .foregroundStyle(.red)
                        .accessibilityIdentifier("settings-delete-all")
                }
                Section("Privacy") {
                    Text("Inventory, storage layouts, dates, history and profile initials stay on this device. Recipes use bundled local content. Online product lookup is optional and off by default; when enabled it sends a barcode to a product service.")
                        .font(UseTypography.supporting)
                    Text("Reminders are scheduled locally. Camera access is used only while scanning.")
                        .font(UseTypography.supporting)
                }
                Section("About") {
                    LabeledContent("Version", value: versionLabel)
                }
            }
            .navigationTitle("Settings")
            .sheet(isPresented: $showingSetupGuide) { SetupGuideView() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .task {
                await environment?.notificationCoordinator.refreshStatus()
            }
            .onChange(of: reminderMinutes) { _, minutes in
                Task { await environment?.notificationCoordinator.setReminderTime(minutes: minutes) }
            }
            .confirmationDialog(
                "Daily summary?",
                isPresented: $showReminderExplanation,
                titleVisibility: .visible
            ) {
                Button("Allow daily summary") {
                    Task { await environment?.notificationCoordinator.enableDailySummary(minutes: reminderMinutes) }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Allow at most one daily summary when items need attention? Use schedules the next 14 daily times and refreshes them when you reopen the app. You can disable reminders anytime.")
            }
            .confirmationDialog(
                "Clear barcode cache?",
                isPresented: $confirmClearCache,
                titleVisibility: .visible
            ) {
                Button("Clear barcode cache", role: .destructive) {
                    clearBarcodeCache()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Saved barcode products will be forgotten. Active items are not deleted.")
            }
            .alert(
                "Barcode cache",
                isPresented: Binding(get: { cacheClearedMessage != nil }, set: { if !$0 { cacheClearedMessage = nil } })
            ) {
                Button("OK", role: .cancel) { cacheClearedMessage = nil }
            } message: {
                Text(cacheClearedMessage ?? "")
            }
            .confirmationDialog(
                "Clear history?",
                isPresented: $confirmClearHistory,
                titleVisibility: .visible
            ) {
                Button("Clear history", role: .destructive) {
                    clearHistory()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Removal statistics will be erased. Your stored food is unaffected.")
            }
            .alert(
                "Removal history",
                isPresented: Binding(get: { historyClearedMessage != nil }, set: { if !$0 { historyClearedMessage = nil } })
            ) {
                Button("OK", role: .cancel) { historyClearedMessage = nil }
            } message: {
                Text(historyClearedMessage ?? "")
            }
        }
        .presentationDragIndicator(.visible)
    }

    private var versionLabel: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        return build.map { "\(version) (\($0))" } ?? version
    }

    private var isNotificationDenied: Bool {
        environment?.notificationCoordinator.authorizationStatus == .denied
    }

    /// Explain before changing the preference or requesting system permission.
    /// The coordinator owns the enable write after permission is granted; its
    /// write must not open another consent dialog.
    private var dailySummaryBinding: Binding<Bool> {
        Binding(
            get: { dailySummaryEnabled },
            set: { enabled in
                guard enabled != dailySummaryEnabled else { return }
                if enabled {
                    showReminderExplanation = true
                } else {
                    dailySummaryEnabled = false
                    Task { await environment?.notificationCoordinator.disableDailySummary() }
                }
            }
        )
    }

    private var reminderTimeBinding: Binding<Date> {
        Binding(
            get: {
                let calendar = Calendar.current
                let minutes = max(0, min(1439, reminderMinutes))
                let start = calendar.startOfDay(for: Date())
                return calendar.date(byAdding: .minute, value: minutes, to: start) ?? start
            },
            set: { date in
                let components = Calendar.current.dateComponents([.hour, .minute], from: date)
                reminderMinutes = ((components.hour ?? 0) % 24) * 60 + (components.minute ?? 0)
            }
        )
    }

    private func clearBarcodeCache() {
        guard let environment else {
            cacheClearedMessage = "Local storage is unavailable."
            return
        }
        do {
            try environment.barcodeCache.clear()
            cacheClearedMessage = "Saved barcode products were cleared."
        } catch {
            cacheClearedMessage = (error as? UseError)?.errorDescription ?? error.localizedDescription
        }
    }

    /// PRD-SET-001 / PRD-INS-003: history is cleared separately from active
    /// inventory, with a destructive confirmation.
    private func clearHistory() {
        guard let environment else {
            historyClearedMessage = "Local storage is unavailable."
            return
        }
        do {
            try environment.foodRepository.clearHistory()
            historyClearedMessage = "Removal history was cleared."
        } catch {
            historyClearedMessage = (error as? UseError)?.errorDescription ?? error.localizedDescription
        }
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        openURL(url)
    }
}

#Preview {
    SettingsView()
}