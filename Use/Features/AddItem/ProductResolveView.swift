//
//  ProductResolveView.swift
//  Use
//
//  Created by Use project contributors on 06/08/2026.
//

import SwiftData
import SwiftUI

/// Generic classification for an unknown barcode (PRD-BAR-003/004). The
/// barcode never blocks creation: the user supplies a name and category, and
/// the result is cached locally as a user correction on save.
struct ProductResolveView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.appEnvironment) private var environment

    let onConfirm: (String, String, String?) -> Void
    let onCancel: () -> Void

    @State private var genericName = "Scanned item"
    @State private var categoryID = "unknown"
    @State private var brand = ""
    @State private var recentSuggestions: [RecentFoodSuggestion] = []

    var body: some View {
        Form {
            Section {
                TextField("What is it?", text: $genericName)
                    .accessibilityIdentifier("scan-classify-name-field")
            } header: {
                Text("Name")
            }

            Section {
                if !recentSuggestions.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: UseSpacing.base) {
                            ForEach(recentSuggestions) { suggestion in
                                Button {
                                    genericName = suggestion.genericName
                                    categoryID = suggestion.categoryID
                                } label: {
                                    Text(suggestion.genericName)
                                        .font(UseTypography.body)
                                        .padding(.horizontal, UseSpacing.gutter)
                                        .padding(.vertical, UseSpacing.base)
                                        .background(UseColor.freshTint, in: Capsule())
                                }
                                .frame(minHeight: UseMetrics.minimumTarget)
                                .accessibilityLabel("Add \(suggestion.genericName)")
                            }
                        }
                    }
                    .listRowInsets(EdgeInsets())
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: UseSpacing.base) {
                        ForEach(FoodCatalog.categories) { category in
                            let isSelected = categoryID == category.id
                            Button {
                                categoryID = category.id
                            } label: {
                                Label(category.title, systemImage: category.systemImage)
                                    .font(UseTypography.body)
                                    .padding(.horizontal, UseSpacing.gutter)
                                    .padding(.vertical, UseSpacing.base)
                                    .background(isSelected ? UseColor.ctaBlack : UseColor.surface, in: Capsule())
                                    .foregroundStyle(isSelected ? Color.white : UseColor.textPrimary)
                            }
                            .frame(minHeight: UseMetrics.minimumTarget)
                            .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                        }
                    }
                }
                .listRowInsets(EdgeInsets())
            } header: {
                Text("Category")
            }

            Section("Brand (optional)") {
                TextField("Brand", text: $brand)
                    .accessibilityIdentifier("scan-classify-brand-field")
            }

            Section {
                Button {
                    let name = genericName.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !name.isEmpty else { return }
                    onConfirm(name, categoryID, brand.isEmpty ? nil : brand)
                } label: {
                    Text("Save and continue")
                        .font(UseTypography.button)
                        .frame(maxWidth: .infinity, minHeight: UseMetrics.minimumTarget)
                }
                .accessibilityIdentifier("save-classification-button")

                Button("Cancel", role: .cancel) {
                    onCancel()
                }
                .frame(minHeight: UseMetrics.minimumTarget)
                .accessibilityIdentifier("cancel-classification-button")
            }
        }
        .navigationTitle("Name it")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            recentSuggestions = environment?.recentFoods.suggestions(context: modelContext, limit: 8) ?? []
        }
    }
}

#Preview {
    NavigationStack {
        ProductResolveView(onConfirm: { _, _, _ in }, onCancel: {})
    }
}