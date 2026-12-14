//
//  CategoryManagementView.swift
//  Worthly
//

import SwiftUI
import SwiftData

public struct CategoryManagementView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \CategoryItem.name) private var categories: [CategoryItem]
    @Query private var transactions: [TransactionItem]
    
    @AppStorage("monthly_budget") private var overallMonthlyBudget: Double = 15000.0
    @AppStorage("default_currency") private var defaultCurrency: String = "HKD"
    @AppStorage("app_language") private var appLanguage: String = "en"
    @AppStorage("is_privacy_mode") private var isPrivacyMode: Bool = false
    
    public let isModal: Bool
    
    @State private var showingAddCategory = false
    @State private var categoryToEdit: CategoryItem? = nil
    
    public init(isModal: Bool = true) {
        self.isModal = isModal
    }
    
    private var activeCategories: [CategoryItem] {
        categories.filter { !$0.isDeleted }
    }
    
    /// Current calendar month's non-reimbursable expense totals keyed by Category UUID
    private var currentMonthSpendByCategory: [UUID: Double] {
        let calendar = Calendar.current
        let now = Date()
        var totals: [UUID: Double] = [:]
        for tx in transactions {
            guard !tx.isDeleted,
                  tx.type == .expense,
                  !tx.isExcludedFromBudget,
                  calendar.isDate(tx.timestamp, equalTo: now, toGranularity: .month),
                  let catId = tx.category?.id else { continue }
            totals[catId, default: 0.0] += tx.amount
        }
        return totals
    }
    
    private var budgetedCategories: [CategoryItem] {
        activeCategories.filter { $0.activeMonthlyBudget != nil }
    }
    
    private var totalAllocatedBudget: Double {
        budgetedCategories.reduce(0.0) { $0 + ($1.activeMonthlyBudget ?? 0.0) }
    }
    
    public var body: some View {
        if isModal {
            NavigationStack {
                categoryListContent
            }
        } else {
            categoryListContent
        }
    }
    
    @ViewBuilder
    private var categoryListContent: some View {
        let spendMap = currentMonthSpendByCategory
        let overBudgetCount = budgetedCategories.filter { cat in
            guard let cap = cat.activeMonthlyBudget else { return false }
            return (spendMap[cat.id] ?? 0.0) > cap
        }.count
        
        List {
            // MARK: - 1. Category Budget Allocation Summary Banner
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label(L10n.tr("Category Budgets", lang: appLanguage), systemImage: "target")
                            .font(.caption.bold())
                            .foregroundStyle(.blue)
                        Spacer()
                        Text("\(budgetedCategories.count) / \(activeCategories.count) \(L10n.tr("set", lang: appLanguage))")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    
                    if budgetedCategories.isEmpty {
                        Text(L10n.tr("Tap any category below to set an optional monthly spending limit.", lang: appLanguage))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(isPrivacyMode ? "\(defaultCurrency) ••••" : AppFormatters.formatCurrency(totalAllocatedBudget, currency: defaultCurrency, fractionDigits: 0))
                                .font(.system(size: 24, weight: .bold, design: .rounded))
                                .foregroundStyle(.primary)
                            if overallMonthlyBudget > 0 {
                                Text("/ \(isPrivacyMode ? "••••" : AppFormatters.formatCurrency(overallMonthlyBudget, currency: defaultCurrency, fractionDigits: 0))")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        
                        if overallMonthlyBudget > 0 {
                            let allocationRatio = totalAllocatedBudget / overallMonthlyBudget
                            ProgressView(value: min(1.0, allocationRatio))
                                .tint(allocationRatio > 1.0 ? .orange : .blue)
                            
                            HStack {
                                if totalAllocatedBudget > overallMonthlyBudget {
                                    let excess = totalAllocatedBudget - overallMonthlyBudget
                                    Label(
                                        "\(L10n.tr("Exceeds total budget by", lang: appLanguage)) \(isPrivacyMode ? "••••" : AppFormatters.formatCurrency(excess, currency: defaultCurrency, fractionDigits: 0))",
                                        systemImage: "exclamationmark.triangle.fill"
                                    )
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(.orange)
                                } else {
                                    let unallocated = overallMonthlyBudget - totalAllocatedBudget
                                    Text("\(L10n.tr("Unallocated", lang: appLanguage)): \(isPrivacyMode ? "••••" : AppFormatters.formatCurrency(unallocated, currency: defaultCurrency, fractionDigits: 0))")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                
                                Spacer()
                                
                                if overBudgetCount > 0 {
                                    Text("\(overBudgetCount) \(L10n.tr("Over Budget", lang: appLanguage))")
                                        .font(.caption2.bold())
                                        .foregroundStyle(.red)
                                }
                            }
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            
            // MARK: - 2. Categories List with Live Monthly Budget Bars
            Section {
                ForEach(activeCategories) { category in
                    let spent = spendMap[category.id] ?? 0.0
                    Button {
                        categoryToEdit = category
                    } label: {
                        categoryRow(category: category, spentThisMonth: spent)
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            deleteCategory(category)
                        } label: {
                            Label(L10n.tr("Delete", lang: appLanguage), systemImage: "trash")
                        }
                    }
                }
                .onDelete(perform: deleteOffsets)
            } header: {
                Text("\(L10n.tr("Categories", lang: appLanguage)) (\(activeCategories.count))")
                    .lineLimit(1)
            } footer: {
                Text(L10n.tr("Tap a category to edit its name, icon, color, or monthly budget limit.", lang: appLanguage))
            }
        }
        .navigationTitle(L10n.tr("Manage Categories", lang: appLanguage))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isModal {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Done", lang: appLanguage)) { dismiss() }
                        .bold()
                        .lineLimit(1)
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingAddCategory = true
                } label: {
                    Image(systemName: "plus")
                }
                .lineLimit(1)
            }
        }
        .sheet(isPresented: $showingAddCategory) {
            CategoryEditSheet(category: nil)
        }
        .sheet(item: $categoryToEdit) { category in
            CategoryEditSheet(category: category)
        }
    }
    
    @ViewBuilder
    private func categoryRow(category: CategoryItem, spentThisMonth: Double) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 14) {
                Image(systemName: category.iconName)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(Color(hex: category.colorHex))
                    .clipShape(Circle())
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(category.name)
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    
                    if let cap = category.activeMonthlyBudget {
                        let isOver = spentThisMonth > cap
                        if isOver {
                            let overBy = spentThisMonth - cap
                            Text("\(L10n.tr("Over Budget", lang: appLanguage)) • +\(isPrivacyMode ? "••••" : AppFormatters.formatCurrency(overBy, currency: defaultCurrency, fractionDigits: 0))")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.red)
                                .lineLimit(1)
                        } else {
                            let left = cap - spentThisMonth
                            Text("\(isPrivacyMode ? "••••" : AppFormatters.formatCurrency(left, currency: defaultCurrency, fractionDigits: 0)) \(L10n.tr("remaining", lang: appLanguage))")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    } else {
                        Text(L10n.tr("No monthly limit", lang: appLanguage))
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                }
                
                Spacer()
                
                if let cap = category.activeMonthlyBudget {
                    let ratio = spentThisMonth / cap
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(
                            isPrivacyMode
                            ? "•••• / ••••"
                            : "\(AppFormatters.formatCurrency(spentThisMonth, currency: defaultCurrency, fractionDigits: 0)) / \(cap.financialIntegerFormatted)"
                        )
                        .font(.caption.bold())
                        .foregroundStyle(ratio > 1.0 ? .red : .primary)
                        .lineLimit(1)
                        
                        Text(isPrivacyMode ? "••%" : "\(Int(min(999, (ratio * 100).rounded())))%")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(ratio > 1.0 ? .red : (ratio > 0.8 ? .orange : .secondary))
                            .lineLimit(1)
                    }
                } else if spentThisMonth > 0 {
                    Text(isPrivacyMode ? "••••" : AppFormatters.formatCurrency(spentThisMonth, currency: defaultCurrency, fractionDigits: 0))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            
            if let cap = category.activeMonthlyBudget {
                let ratio = spentThisMonth / cap
                let barColor: Color = ratio > 1.0 ? .red : (ratio > 0.8 ? .orange : Color(hex: category.colorHex))
                ProgressView(value: min(1.0, max(0.0, ratio)))
                    .tint(barColor)
                    .padding(.leading, 52)
            }
        }
        .padding(.vertical, 2)
    }
    
    private func deleteCategory(_ category: CategoryItem) {
        withAnimation {
            modelContext.delete(category)
            AppDataStore.saveContext(modelContext)
        }
    }
    
    private func deleteOffsets(offsets: IndexSet) {
        withAnimation {
            let targets = offsets.map { activeCategories[$0] }
            for item in targets {
                modelContext.delete(item)
            }
            AppDataStore.saveContext(modelContext)
        }
    }
}

public struct CategoryEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    
    @AppStorage("monthly_budget") private var overallMonthlyBudget: Double = 15000.0
    @AppStorage("default_currency") private var defaultCurrency: String = "HKD"
    @AppStorage("app_language") private var appLanguage: String = "en"
    
    let category: CategoryItem?
    
    @State private var name: String = ""
    @State private var selectedIcon: String = "tag.fill"
    @State private var selectedColorHex: String = "#007AFF"
    @State private var budgetString: String = ""
    @State private var showingSaveError: Bool = false
    @FocusState private var isBudgetFieldFocused: Bool
    
    public static let availableIcons = [
        "wave.3.forward.circle.fill", "fork.knife", "cup.and.saucer.fill", "tram.fill", "car.fill",
        "cart.fill", "bag.fill", "bolt.fill", "tv.fill",
        "heart.fill", "airplane", "house.fill", "cross.case.fill",
        "graduationcap.fill", "gift.fill", "gamecontroller.fill", "tag.fill",
        "pawprint.fill", "briefcase.fill", "film.fill", "creditcard.fill", "ellipsis.circle.fill"
    ]
    
    public static let availableColors = [
        "#007AFF", "#34C759", "#FF9500", "#FF2D55",
        "#AF52DE", "#5856D6", "#FF3B30", "#5AC8FA",
        "#00C7BE", "#FFCC00", "#8E8E93", "#30B0C7"
    ]
    
    public init(category: CategoryItem?) {
        self.category = category
        _name = State(initialValue: category?.name ?? "")
        _selectedIcon = State(initialValue: category?.iconName ?? "tag.fill")
        _selectedColorHex = State(initialValue: category?.colorHex ?? "#007AFF")
        if let existingBudget = category?.activeMonthlyBudget {
            _budgetString = State(initialValue: String(format: "%.0f", existingBudget))
        } else {
            _budgetString = State(initialValue: "")
        }
    }
    
    private var parsedBudget: Double? {
        let trimmed = budgetString.replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let val = Double(trimmed), val.isFinite, val > 0 else { return nil }
        return (val * 100).rounded() / 100
    }
    
    public var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("Category Name", lang: appLanguage)) {
                    TextField(L10n.tr("Name (e.g. Coffee, Pets, Rent)", lang: appLanguage), text: $name)
                        .lineLimit(1)
                }
                
                Section {
                    HStack(spacing: 8) {
                        Text(defaultCurrency)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                        
                        TextField(L10n.tr("No monthly limit", lang: appLanguage), text: $budgetString)
                            .keyboardType(.decimalPad)
                            .focused($isBudgetFieldFocused)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.blue)
                        
                        if !budgetString.isEmpty {
                            Button {
                                budgetString = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.tertiary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    
                    if let validBudget = parsedBudget {
                        let daysInMonth = Calendar.current.range(of: .day, in: .month, for: Date())?.count ?? 30
                        let dailyAllowance = validBudget / Double(daysInMonth)
                        HStack {
                            Text(L10n.tr("Approx. Daily Target", lang: appLanguage))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("\(AppFormatters.formatCurrency(dailyAllowance, currency: defaultCurrency)) / \(L10n.tr("day", lang: appLanguage))")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                        
                        if overallMonthlyBudget > 0 {
                            let sharePct = Int(((validBudget / overallMonthlyBudget) * 100).rounded())
                            HStack {
                                Text(L10n.tr("Share of Monthly Budget", lang: appLanguage))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text("\(sharePct)%")
                                    .font(.caption.bold())
                                    .foregroundStyle(validBudget > overallMonthlyBudget ? .orange : .blue)
                            }
                        }
                    }
                } header: {
                    Text(L10n.tr("Monthly Budget Limit (Optional)", lang: appLanguage))
                } footer: {
                    Text(L10n.tr("Leave blank if you don't want a spending cap for this category.", lang: appLanguage))
                }
                
                Section(L10n.tr("Preview", lang: appLanguage)) {
                    HStack {
                        Spacer()
                        VStack(spacing: 8) {
                            Image(systemName: selectedIcon)
                                .font(.title)
                                .foregroundStyle(.white)
                                .frame(width: 60, height: 60)
                                .background(Color(hex: selectedColorHex))
                                .clipShape(Circle())
                            
                            Text(name.isEmpty ? L10n.tr("Category Name", lang: appLanguage) : name)
                                .font(.headline)
                                .lineLimit(1)
                            
                            if let validBudget = parsedBudget {
                                Text("\(AppFormatters.formatCurrency(validBudget, currency: defaultCurrency, fractionDigits: 0)) / \(L10n.tr("month", lang: appLanguage))")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 3)
                                    .background(Color.blue.opacity(0.12))
                                    .foregroundStyle(.blue)
                                    .clipShape(Capsule())
                            }
                        }
                        Spacer()
                    }
                    .padding(.vertical, 8)
                }
                
                Section(L10n.tr("Choose Icon", lang: appLanguage)) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 14) {
                        ForEach(Self.availableIcons, id: \.self) { icon in
                            Button {
                                selectedIcon = icon
                            } label: {
                                Image(systemName: icon)
                                    .font(.title2)
                                    .frame(width: 44, height: 44)
                                    .background(selectedIcon == icon ? Color(hex: selectedColorHex).opacity(0.2) : Color(.tertiarySystemFill))
                                    .foregroundStyle(selectedIcon == icon ? Color(hex: selectedColorHex) : .primary)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(selectedIcon == icon ? Color(hex: selectedColorHex) : Color.clear, lineWidth: 2)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }
                
                Section(L10n.tr("Choose Color", lang: appLanguage)) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 14) {
                        ForEach(Self.availableColors, id: \.self) { hex in
                            Button {
                                selectedColorHex = hex
                            } label: {
                                Circle()
                                    .fill(Color(hex: hex))
                                    .frame(width: 36, height: 36)
                                    .overlay(
                                        Circle()
                                            .stroke(Color.primary, lineWidth: selectedColorHex == hex ? 3 : 0)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(category == nil ? L10n.tr("New Category", lang: appLanguage) : L10n.tr("Edit Category", lang: appLanguage))
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Cancel", lang: appLanguage)) { dismiss() }
                        .lineLimit(1)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("Save", lang: appLanguage)) {
                        if saveCategory() {
                            dismiss()
                        } else {
                            showingSaveError = true
                        }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .bold()
                    .lineLimit(1)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(L10n.tr("Done", lang: appLanguage)) {
                        isBudgetFieldFocused = false
                    }
                    .bold()
                }
            }
            .alert(L10n.tr("Save Failed", lang: appLanguage), isPresented: $showingSaveError) {
                Button(L10n.tr("OK", lang: appLanguage), role: .cancel) {}
            } message: {
                Text(AppDataStore.lastSaveError ?? "Could not save category.")
            }
        }
    }
    
    private func saveCategory() -> Bool {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let budgetVal = parsedBudget
        if let existing = category {
            existing.name = trimmedName
            existing.iconName = selectedIcon
            existing.colorHex = selectedColorHex
            existing.monthlyBudget = budgetVal
        } else {
            let newCat = CategoryItem(
                name: trimmedName,
                iconName: selectedIcon,
                colorHex: selectedColorHex,
                monthlyBudget: budgetVal
            )
            modelContext.insert(newCat)
        }
        return AppDataStore.saveContext(modelContext)
    }
}
