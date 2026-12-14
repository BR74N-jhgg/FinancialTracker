//
//  CategoryBreakdownReportView.swift
//  Worthly
//

import SwiftUI
import SwiftData
import Charts

// MARK: - Report 6: Category Breakdown & Per-Category Budget Health
struct CategoryBreakdownReportView: View {
    let transactions: [TransactionItem]
    let currency: String
    var budgetMonthMultiplier: Double? = 1.0
    
    @Query(sort: \CategoryItem.name) private var allCategories: [CategoryItem]
    @AppStorage("app_language") private var appLanguage: String = "en"
    @AppStorage("is_privacy_mode") private var isPrivacyMode: Bool = false
    
    @State private var categoryTotals: [CatTotal] = []
    @State private var budgetedCategoryStats: [CatTotal] = []
    @State private var grandTotal: Double = 1.0
    @State private var showingCategoryManager = false
    
    private var calculationKey: Int {
        var hasher = Hasher()
        hasher.combine(transactions.count)
        hasher.combine(appLanguage)
        hasher.combine(budgetMonthMultiplier ?? -1.0)
        for cat in allCategories where !cat.isDeleted {
            hasher.combine(cat.id)
            hasher.combine(cat.name)
            hasher.combine(cat.iconName)
            hasher.combine(cat.colorHex)
            hasher.combine(cat.monthlyBudget ?? -1.0)
        }
        for item in transactions {
            hasher.combine(item.id)
            hasher.combine(item.amount)
            hasher.combine(item.typeRaw)
            hasher.combine(item.isExcludedFromBudget)
            hasher.combine(item.category?.name)
            hasher.combine(item.category?.iconName)
            hasher.combine(item.category?.colorHex)
            hasher.combine(item.category?.monthlyBudget ?? -1.0)
        }
        return hasher.finalize()
    }
    
    nonisolated private struct CatInput: Sendable {
        let name: String
        let icon: String
        let colorHex: String
        let amount: Double
        let monthlyBudget: Double?
    }
    
    nonisolated private struct DefinedBudgetCat: Sendable {
        let name: String
        let icon: String
        let colorHex: String
        let scaledBudget: Double
    }
    
    private func computeMetrics() async {
        let defaultCat = L10n.tr("Uncategorized", lang: appLanguage)
        let multiplier = budgetMonthMultiplier
        
        let definedBudgets: [DefinedBudgetCat] = {
            guard let mult = multiplier, mult > 0 else { return [] }
            return allCategories.compactMap { cat in
                guard !cat.isDeleted, let baseCap = cat.activeMonthlyBudget else { return nil }
                return DefinedBudgetCat(
                    name: cat.name,
                    icon: cat.iconName,
                    colorHex: cat.colorHex,
                    scaledBudget: baseCap * mult
                )
            }
        }()
        
        let inputs: [CatInput] = transactions.compactMap { item in
            guard !item.isDeleted && item.type == .expense && !item.isExcludedFromBudget else { return nil }
            let name = item.category?.name ?? defaultCat
            let icon = item.category?.iconName ?? "tag.fill"
            let color = item.category?.colorHex ?? "#8E8E93"
            let scaledCap: Double? = {
                guard let mult = multiplier, mult > 0, let base = item.category?.activeMonthlyBudget else { return nil }
                return base * mult
            }()
            return CatInput(name: name, icon: icon, colorHex: color, amount: item.amount, monthlyBudget: scaledCap)
        }
        
        let result = await Task.detached(priority: .userInitiated) { () -> ([CatTotal], [CatTotal], Double) in
            var groupedTotals = [String: Double]()
            var metaMap = [String: (icon: String, color: String, cap: Double?)]()
            
            for item in inputs {
                groupedTotals[item.name, default: 0.0] += item.amount
                if metaMap[item.name] == nil {
                    metaMap[item.name] = (item.icon, item.colorHex, item.monthlyBudget)
                }
            }
            
            let spendTotals = groupedTotals.map { name, total in
                let meta = metaMap[name] ?? ("tag.fill", "#8E8E93", nil)
                return CatTotal(name: name, icon: meta.icon, colorHex: meta.color, total: total, budgetCap: meta.cap)
            }.sorted { $0.total > $1.total }
            
            // Build complete list of budgeted categories (including $0-spend categories) sorted by utilization %
            let budgetStats: [CatTotal] = definedBudgets.map { def in
                let spent = groupedTotals[def.name] ?? 0.0
                return CatTotal(
                    name: def.name,
                    icon: def.icon,
                    colorHex: def.colorHex,
                    total: spent,
                    budgetCap: def.scaledBudget
                )
            }.sorted { lhs, rhs in
                let lhsRatio = lhs.total / max(1.0, lhs.budgetCap ?? 1.0)
                let rhsRatio = rhs.total / max(1.0, rhs.budgetCap ?? 1.0)
                if abs(lhsRatio - rhsRatio) > 0.0001 {
                    return lhsRatio > rhsRatio
                }
                return lhs.total > rhs.total
            }
            
            let gTotal = max(1.0, spendTotals.reduce(0.0) { $0 + $1.total })
            return (spendTotals, budgetStats, gTotal)
        }.value
        
        self.categoryTotals = result.0
        self.budgetedCategoryStats = result.1
        self.grandTotal = result.2
    }
    
    var body: some View {
        VStack(spacing: 20) {
            // MARK: - 1. Category Donut Chart
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(L10n.tr("Breakdown by Category", lang: appLanguage))
                        .font(.headline)
                        .lineLimit(1)
                    Spacer()
                    Button {
                        showingCategoryManager = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "target")
                                .font(.caption2)
                            Text(L10n.tr("Manage Budgets", lang: appLanguage))
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.blue.opacity(0.12))
                        .foregroundStyle(.blue)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                
                if categoryTotals.isEmpty {
                    HStack {
                        Spacer()
                        Text(L10n.tr("No expenses logged this month", lang: appLanguage))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 48)
                        Spacer()
                    }
                } else {
                    Chart(categoryTotals) { item in
                        SectorMark(
                            angle: .value("Total", item.total),
                            innerRadius: .ratio(0.6),
                            angularInset: 1.5
                        )
                        .cornerRadius(5)
                        .foregroundStyle(Color(hex: item.colorHex))
                    }
                    .frame(height: 230)
                }
            }
            .padding()
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal)
            
            // MARK: - 2. Per-Category Budget Health Card (when viewing a bounded time period)
            if budgetMonthMultiplier != nil {
                if !budgetedCategoryStats.isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Label(L10n.tr("Category Budgets", lang: appLanguage), systemImage: "target")
                                .font(.headline)
                                .lineLimit(1)
                            Spacer()
                            if let mult = budgetMonthMultiplier, mult > 1.0 {
                                Text("\(Int(mult))× \(L10n.tr("Monthly Budget", lang: appLanguage))")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        
                        ForEach(budgetedCategoryStats) { item in
                            if let cap = item.budgetCap, cap > 0 {
                                let ratio = item.total / cap
                                let isOver = item.total > cap
                                let barColor: Color = isOver ? .red : (ratio > 0.8 ? .orange : Color(hex: item.colorHex))
                                
                                VStack(spacing: 6) {
                                    HStack {
                                        Label(item.name, systemImage: item.icon)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(Color(hex: item.colorHex))
                                            .lineLimit(1)
                                            .truncationMode(.tail)
                                        
                                        Spacer()
                                        
                                        Text(
                                            isPrivacyMode
                                            ? "•••• / ••••"
                                            : "\(AppFormatters.formatCurrency(item.total, currency: currency, fractionDigits: 0)) / \(cap.financialIntegerFormatted)"
                                        )
                                        .font(.subheadline.bold())
                                        .foregroundStyle(isOver ? .red : .primary)
                                        .lineLimit(1)
                                    }
                                    
                                    ProgressView(value: min(1.0, max(0.0, ratio)))
                                        .tint(barColor)
                                    
                                    HStack {
                                        if isOver {
                                            let overBy = item.total - cap
                                            Text("\(L10n.tr("Over Budget", lang: appLanguage)) • +\(isPrivacyMode ? "••••" : AppFormatters.formatCurrency(overBy, currency: currency, fractionDigits: 0))")
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(.red)
                                        } else {
                                            let remaining = cap - item.total
                                            Text("\(isPrivacyMode ? "••••" : AppFormatters.formatCurrency(remaining, currency: currency, fractionDigits: 0)) \(L10n.tr("remaining", lang: appLanguage))")
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                        
                                        Spacer()
                                        
                                        Text(isPrivacyMode ? "••%" : "\(Int(min(999, (ratio * 100).rounded())))%")
                                            .font(.caption2.bold())
                                            .foregroundStyle(isOver ? .red : (ratio > 0.8 ? .orange : .secondary))
                                    }
                                }
                                
                                if item.id != budgetedCategoryStats.last?.id {
                                    Divider()
                                }
                            }
                        }
                    }
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal)
                }
            }
            
            // MARK: - 3. Top Spending Categories Share Breakdown
            if !categoryTotals.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    Text(L10n.tr("Top Spending Categories", lang: appLanguage))
                        .font(.headline)
                        .lineLimit(1)
                    
                    ForEach(categoryTotals) { item in
                        VStack(spacing: 6) {
                            HStack {
                                Label(item.name, systemImage: item.icon)
                                    .font(.subheadline)
                                    .foregroundStyle(Color(hex: item.colorHex))
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                Spacer()
                                Text(isPrivacyMode ? "\(currency) ••••" : item.total.formattedCurrency(currency))
                                    .font(.subheadline.bold())
                                    .lineLimit(1)
                                Text(isPrivacyMode ? "••%" : "\(Int(((item.total / grandTotal) * 100).rounded()))%")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            
                            ProgressView(value: min(1.0, item.total / grandTotal))
                                .tint(Color(hex: item.colorHex))
                        }
                        if item.id != categoryTotals.last?.id {
                            Divider()
                        }
                    }
                }
                .padding()
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal)
            }
        }
        .sheet(isPresented: $showingCategoryManager) {
            CategoryManagementView(isModal: true)
        }
        .task(id: calculationKey) {
            await computeMetrics()
        }
    }
}
