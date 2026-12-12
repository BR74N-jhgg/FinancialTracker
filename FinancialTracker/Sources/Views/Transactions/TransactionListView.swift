//
//  TransactionListView.swift
//  Worthly
//

import SwiftUI
import SwiftData

public struct TransactionDayGroup: Identifiable {
    public let dayStart: Date
    public let items: [TransactionItem]
    public let netAmount: Double
    public let expenseTotal: Double
    
    public var id: Date { dayStart }
}

public struct TransactionListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TransactionItem.timestamp, order: .reverse) private var transactions: [TransactionItem]
    @Query(sort: \CategoryItem.name) private var categories: [CategoryItem]
    @Query(sort: \PaymentMethodItem.name) private var paymentMethods: [PaymentMethodItem]
    
    @AppStorage("app_language") private var appLanguage: String = "en"
    @AppStorage("default_currency") private var defaultCurrency: String = "HKD"
    @AppStorage("is_privacy_mode") private var isPrivacyMode: Bool = false
    
    @State private var searchText = ""
    @State private var selectedTypeFilter: TransactionType? = nil
    @State private var selectedCategoryId: UUID? = nil
    @State private var selectedAccountId: UUID? = nil
    @State private var selectedItemToEdit: TransactionItem? = nil
    @State private var showingAddTransaction = false
    @State private var showingCategoryManager = false
    
    private var hasActiveFilters: Bool {
        !searchText.isEmpty || selectedTypeFilter != nil || selectedCategoryId != nil || selectedAccountId != nil
    }
    
    private var filteredTransactions: [TransactionItem] {
        transactions.filter { item in
            guard !item.isDeleted else { return false }
            
            if let typeFilter = selectedTypeFilter, item.type != typeFilter {
                return false
            }
            
            if let accountId = selectedAccountId {
                let matchesSource = item.paymentMethod?.id == accountId
                let matchesDest = item.toPaymentMethod?.id == accountId
                if !matchesSource && !matchesDest {
                    return false
                }
            }
            
            if let catId = selectedCategoryId, item.category?.id != catId {
                return false
            }
            
            if !searchText.isEmpty {
                let matchesSearch =
                    item.merchant.localizedCaseInsensitiveContains(searchText) ||
                    item.notes.localizedCaseInsensitiveContains(searchText) ||
                    (item.category?.name.localizedCaseInsensitiveContains(searchText) ?? false) ||
                    (item.paymentMethod?.name.localizedCaseInsensitiveContains(searchText) ?? false) ||
                    (item.toPaymentMethod?.name.localizedCaseInsensitiveContains(searchText) ?? false)
                if !matchesSearch {
                    return false
                }
            }
            
            return true
        }
    }
    
    private var groupedByDay: [TransactionDayGroup] {
        let calendar = Calendar.current
        var buckets: [Date: [TransactionItem]] = [:]
        for item in filteredTransactions {
            let day = calendar.startOfDay(for: item.timestamp)
            buckets[day, default: []].append(item)
        }
        
        return buckets.keys.sorted(by: >).map { day in
            let dayItems = (buckets[day] ?? []).sorted { $0.timestamp > $1.timestamp }
            var net: Double = 0.0
            var expenseSum: Double = 0.0
            for tx in dayItems {
                switch tx.type {
                case .income:
                    net += tx.amount
                case .expense:
                    net -= tx.amount
                    if !tx.isExcludedFromBudget {
                        expenseSum += tx.amount
                    }
                case .transfer:
                    break
                }
            }
            return TransactionDayGroup(dayStart: day, items: dayItems, netAmount: net, expenseTotal: expenseSum)
        }
    }
    
    private var filteredSummaryTotals: (income: Double, expense: Double, net: Double) {
        var inc: Double = 0.0
        var exp: Double = 0.0
        for tx in filteredTransactions {
            switch tx.type {
            case .income:
                inc += tx.amount
            case .expense:
                if !tx.isExcludedFromBudget {
                    exp += tx.amount
                }
            case .transfer:
                break
            }
        }
        return (inc, exp, inc - exp)
    }
    
    private var selectedAccountName: String? {
        guard let accountId = selectedAccountId else { return nil }
        return paymentMethods.first(where: { $0.id == accountId })?.name
    }
    
    public init() {}
    
    public var body: some View {
        NavigationStack {
            List {
                filterHeaderSection
                
                if transactions.isEmpty {
                    Section {
                        ContentUnavailableView {
                            Label(L10n.tr("No Transactions Yet", lang: appLanguage), systemImage: "tray")
                        } description: {
                            Text(L10n.tr("No transactions recorded yet.", lang: appLanguage))
                        } actions: {
                            Button {
                                showingAddTransaction = true
                            } label: {
                                Label(L10n.tr("Log Transaction", lang: appLanguage), systemImage: "plus.circle.fill")
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        .padding(.vertical, 24)
                    }
                } else if groupedByDay.isEmpty {
                    Section {
                        ContentUnavailableView {
                            Label(L10n.tr("No Matching Transactions", lang: appLanguage), systemImage: "magnifyingglass")
                        } description: {
                            Text(L10n.tr("Try adjusting your search or clearing active filters.", lang: appLanguage))
                        } actions: {
                            Button(L10n.tr("Clear Filters", lang: appLanguage)) {
                                clearAllFilters()
                            }
                            .buttonStyle(.bordered)
                        }
                        .padding(.vertical, 24)
                    }
                } else {
                    ForEach(groupedByDay) { group in
                        Section {
                            ForEach(group.items) { item in
                                Button {
                                    selectedItemToEdit = item
                                } label: {
                                    TransactionRowView(item: item, defaultCurrency: defaultCurrency, appLanguage: appLanguage, isPrivacyMode: isPrivacyMode)
                                }
                                .buttonStyle(.plain)
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) {
                                        deleteSingleItem(item)
                                    } label: {
                                        Label(L10n.tr("Delete", lang: appLanguage), systemImage: "trash.fill")
                                    }
                                }
                                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                    Button {
                                        selectedItemToEdit = item
                                    } label: {
                                        Label(L10n.tr("Edit", lang: appLanguage), systemImage: "pencil")
                                    }
                                    .tint(.blue)
                                }
                                .contextMenu {
                                    Button {
                                        selectedItemToEdit = item
                                    } label: {
                                        Label(L10n.tr("Edit", lang: appLanguage), systemImage: "pencil")
                                    }
                                    Button(role: .destructive) {
                                        deleteSingleItem(item)
                                    } label: {
                                        Label(L10n.tr("Delete", lang: appLanguage), systemImage: "trash")
                                    }
                                }
                            }
                        } header: {
                            HStack {
                                Text(daySectionTitle(for: group.dayStart))
                                    .font(.caption.bold())
                                    .foregroundStyle(.secondary)
                                    .textCase(nil)
                                Spacer()
                                if isPrivacyMode {
                                    Text("\(defaultCurrency) ••••")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                        .textCase(nil)
                                } else if abs(group.netAmount) > 0.001 {
                                    let prefix = group.netAmount > 0 ? "+" : "-"
                                    Text("\(prefix)\(abs(group.netAmount).formattedCurrency(defaultCurrency))")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(group.netAmount > 0 ? .green : .secondary)
                                        .textCase(nil)
                                }
                            }
                        }
                    }
                }
            }
            .appPullToRefresh()
            .searchable(text: $searchText, prompt: L10n.tr("Search merchant, category, notes", lang: appLanguage))
            .navigationTitle(L10n.tr("Transactions", lang: appLanguage))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button {
                            selectedAccountId = nil
                        } label: {
                            if selectedAccountId == nil {
                                Label(L10n.tr("All Accounts", lang: appLanguage), systemImage: "checkmark")
                            } else {
                                Text(L10n.tr("All Accounts", lang: appLanguage))
                            }
                        }
                        Divider()
                        ForEach(paymentMethods.filter { !$0.isDeleted }) { account in
                            Button {
                                selectedAccountId = account.id
                            } label: {
                                if selectedAccountId == account.id {
                                    Label(account.name, systemImage: "checkmark")
                                } else {
                                    Label(account.name, systemImage: account.iconName)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: selectedAccountId == nil ? "building.columns" : "building.columns.fill")
                            if let accName = selectedAccountName {
                                Text(accName)
                                    .font(.caption.bold())
                                    .lineLimit(1)
                            }
                        }
                        .foregroundStyle(selectedAccountId == nil ? Color.primary : Color.blue)
                    }
                }
                
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showingCategoryManager = true
                    } label: {
                        Image(systemName: "tag")
                    }
                    
                    Button {
                        showingAddTransaction = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.blue)
                    }
                }
            }
            .sheet(isPresented: $showingAddTransaction) {
                AddTransactionView()
            }
            .sheet(item: $selectedItemToEdit) { item in
                EditTransactionView(item: item)
            }
            .sheet(isPresented: $showingCategoryManager) {
                CategoryManagementView()
            }
        }
    }
    
    @ViewBuilder
    private var filterHeaderSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                // 1. Transaction Type Filter Row
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        FilterChip(
                            title: L10n.tr("All", lang: appLanguage),
                            isSelected: selectedTypeFilter == nil
                        ) {
                            selectedTypeFilter = nil
                        }
                        
                        ForEach(TransactionType.allCases, id: \.self) { txType in
                            let icon: String = {
                                switch txType {
                                case .expense: return "arrow.up.right"
                                case .income: return "arrow.down.left"
                                case .transfer: return "arrow.left.arrow.right"
                                }
                            }()
                            FilterChip(
                                title: L10n.tr(txType.rawValue, lang: appLanguage),
                                icon: icon,
                                isSelected: selectedTypeFilter == txType
                            ) {
                                selectedTypeFilter = (selectedTypeFilter == txType) ? nil : txType
                            }
                        }
                        
                        if let accName = selectedAccountName {
                            FilterChip(
                                title: "\(accName) ✕",
                                icon: "building.columns.fill",
                                isSelected: true
                            ) {
                                selectedAccountId = nil
                            }
                        }
                    }
                }
                
                // 2. Category Filter Row (when not filtering solely Transfers)
                if selectedTypeFilter != .transfer {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            FilterChip(
                                title: L10n.tr("All Categories", lang: appLanguage),
                                isSelected: selectedCategoryId == nil
                            ) {
                                selectedCategoryId = nil
                            }
                            
                            ForEach(categories.filter { !$0.isDeleted }) { cat in
                                FilterChip(
                                    title: cat.name,
                                    icon: cat.iconName,
                                    isSelected: selectedCategoryId == cat.id
                                ) {
                                    selectedCategoryId = (selectedCategoryId == cat.id) ? nil : cat.id
                                }
                            }
                        }
                    }
                }
                
                // 3. Compact Summary Bar when transactions exist
                if !filteredTransactions.isEmpty {
                    let summary = filteredSummaryTotals
                    HStack {
                        Text("\(filteredTransactions.count) \(L10n.tr("transactions", lang: appLanguage))")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                        
                        Spacer()
                        
                        if isPrivacyMode {
                            Text("\(defaultCurrency) ••••")
                                .font(.caption2.bold())
                                .foregroundStyle(.secondary)
                        } else if selectedTypeFilter == .income {
                            Text("+\(summary.income.formattedCurrency(defaultCurrency))")
                                .font(.caption2.bold())
                                .foregroundStyle(.green)
                        } else if selectedTypeFilter == .expense {
                            Text("-\(summary.expense.formattedCurrency(defaultCurrency))")
                                .font(.caption2.bold())
                                .foregroundStyle(.primary)
                        } else if hasActiveFilters {
                            let prefix = summary.net >= 0 ? "+" : "-"
                            Text("\(L10n.tr("Expense", lang: appLanguage)): \(summary.expense.formattedCurrency(defaultCurrency))  •  \(prefix)\(abs(summary.net).formattedCurrency(defaultCurrency))")
                                .font(.caption2.bold())
                                .foregroundStyle(summary.net >= 0 ? .green : .secondary)
                        }
                    }
                    .padding(.top, 2)
                }
            }
            .padding(.vertical, 4)
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
    }
    
    private func daySectionTitle(for date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return L10n.tr("Today", lang: appLanguage)
        }
        if calendar.isDateInYesterday(date) {
            return L10n.tr("Yesterday", lang: appLanguage)
        }
        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: Date())
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: appLanguage)
        if appLanguage.hasPrefix("zh") {
            formatter.dateFormat = sameYear ? "M月d日 (EEE)" : "yyyy年M月d日 (EEE)"
        } else {
            formatter.dateFormat = sameYear ? "EEE, MMM d" : "MMM d, yyyy"
        }
        return formatter.string(from: date)
    }
    
    private func clearAllFilters() {
        searchText = ""
        selectedTypeFilter = nil
        selectedCategoryId = nil
        selectedAccountId = nil
    }
    
    private func deleteSingleItem(_ item: TransactionItem) {
        withAnimation {
            let affectedIds = Set([item.paymentMethod?.id, item.toPaymentMethod?.id].compactMap { $0 })
            modelContext.delete(item)
            AppDataStore.saveContext(modelContext)
            AccountBalanceManager.shared.recalculateBalances(
                forAccountIds: affectedIds.isEmpty ? nil : affectedIds,
                context: modelContext
            )
            WidgetSyncManager.shared.syncWidget(context: modelContext)
        }
    }
}

struct FilterChip: View {
    let title: String
    var icon: String? = nil
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let icon = icon {
                    Image(systemName: icon).font(.caption2)
                }
                Text(title).font(.caption.bold()).lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(isSelected ? Color.blue : Color(.secondarySystemFill))
            .foregroundStyle(isSelected ? .white : .primary)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

public struct TransactionRowView: View {
    let item: TransactionItem
    var defaultCurrency: String = "HKD"
    var appLanguage: String = "en"
    var isPrivacyMode: Bool = false
    
    public init(
        item: TransactionItem,
        defaultCurrency: String = "HKD",
        appLanguage: String = "en",
        isPrivacyMode: Bool = false
    ) {
        self.item = item
        self.defaultCurrency = defaultCurrency
        self.appLanguage = appLanguage
        self.isPrivacyMode = isPrivacyMode
    }
    
    public var body: some View {
        let icon = item.type == .transfer ? "arrow.left.arrow.right" : (item.category?.iconName ?? "tag.fill")
        let bgColor = item.type == .transfer ? Color.orange : Color(hex: item.category?.colorHex ?? "#007AFF")
        let displayCurrency = item.currency.isEmpty ? defaultCurrency : item.currency
        
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(bgColor)
                .clipShape(Circle())
            
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Text(item.merchant.isEmpty ? (item.category?.name ?? L10n.tr("General", lang: appLanguage)) : item.merchant)
                        .font(.body.weight(.medium))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    
                    if item.ruleId != nil {
                        Image(systemName: "repeat")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.blue)
                    }
                }
                
                HStack(spacing: 6) {
                    Image(systemName: item.paymentMethod?.iconName ?? "creditcard")
                    if item.type == .transfer,
                       let fromName = item.paymentMethod?.name,
                       let toName = item.toPaymentMethod?.name {
                        Text("\(fromName) → \(toName)")
                            .lineLimit(1)
                    } else if let pmName = item.paymentMethod?.name {
                        Text(pmName)
                            .lineLimit(1)
                    }
                    Text("•")
                    Text(item.timestamp, format: .dateTime.hour().minute())
                        .lineLimit(1)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 2) {
                if isPrivacyMode {
                    Text("\(displayCurrency) ••••")
                        .font(.body.bold())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else {
                    HStack(spacing: 2) {
                        if item.type == .transfer {
                            Text("⇄")
                                .font(.caption.bold())
                                .foregroundStyle(.orange)
                        } else {
                            Text(item.type == .expense ? "-" : "+")
                        }
                        Text(item.amount.formattedCurrency(displayCurrency))
                    }
                    .font(.body.bold())
                    .foregroundStyle(item.type == .expense ? Color.primary : (item.type == .transfer ? Color.orange : Color.green))
                    .lineLimit(1)
                }
                
                if item.isExcludedFromBudget {
                    Text(L10n.tr("Reimbursable", lang: appLanguage))
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Color.purple.opacity(0.15))
                        .foregroundStyle(.purple)
                        .clipShape(Capsule())
                }
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 2)
    }
}
