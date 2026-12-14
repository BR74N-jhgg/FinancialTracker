//
//  AnalyticsView.swift
//  Worthly
//

import SwiftUI
import SwiftData

public struct AnalyticsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var transactions: [TransactionItem]
    @AppStorage("monthly_budget") private var monthlyBudget: Double = 15000.0
    @AppStorage("default_currency") private var defaultCurrency: String = "HKD"
    @AppStorage("app_language") private var appLanguage: String = "en"
    @AppStorage("analytics_time_period") private var selectedPeriodRaw: String = AnalyticsTimePeriod.thisMonth.rawValue
    @AppStorage("is_privacy_mode") private var isPrivacyMode: Bool = false
    
    // Default to Day of Week
    @State private var selectedReport: AnalyticsReportType = .dayOfWeek
    
    private var selectedPeriod: AnalyticsTimePeriod {
        get { AnalyticsTimePeriod(rawValue: selectedPeriodRaw) ?? .thisMonth }
        nonmutating set { selectedPeriodRaw = newValue.rawValue }
    }
    
    private var periodTransactions: [TransactionItem] {
        selectedPeriod.filter(transactions)
    }
    
    private var periodTotals: (expense: Double, income: Double) {
        var exp: Double = 0.0
        var inc: Double = 0.0
        for tx in periodTransactions {
            if tx.type == .expense && !tx.isExcludedFromBudget {
                exp += tx.amount
            } else if tx.type == .income {
                inc += tx.amount
            }
        }
        return (exp, inc)
    }
    
    public init() {}
    
    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // 1. Time Period Filter Bar
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(AnalyticsTimePeriod.allCases) { period in
                                Button {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        selectedPeriodRaw = period.rawValue
                                    }
                                } label: {
                                    Text(L10n.tr(period.rawValue, lang: appLanguage))
                                        .font(.caption.weight(selectedPeriod == period ? .bold : .medium))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(selectedPeriod == period ? Color.primary : Color(.tertiarySystemFill))
                                        .foregroundStyle(selectedPeriod == period ? Color(.systemBackground) : Color.primary)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal)
                        .padding(.top, 4)
                    }
                    
                    // 2. Report Type Horizontal Selector
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(AnalyticsReportType.allCases) { report in
                                Button {
                                    selectedReport = report
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: report.icon)
                                            .font(.caption2)
                                        Text(L10n.tr(report.rawValue, lang: appLanguage))
                                            .font(.caption.bold())
                                            .lineLimit(1)
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(selectedReport == report ? Color.blue : Color(.secondarySystemFill))
                                    .foregroundStyle(selectedReport == report ? .white : .primary)
                                    .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal)
                    }
                    
                    // 3. Compact Period Summary Strip
                    if !periodTransactions.isEmpty {
                        let totals = periodTotals
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L10n.tr(selectedPeriod.rawValue, lang: appLanguage))
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Text("\(periodTransactions.count) \(L10n.tr("transactions", lang: appLanguage))")
                                    .font(.caption.bold())
                                    .foregroundStyle(.primary)
                            }
                            Spacer()
                            HStack(spacing: 14) {
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(L10n.tr("Expense", lang: appLanguage))
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                    Text(isPrivacyMode ? "••••" : totals.expense.formattedCurrency(defaultCurrency))
                                        .font(.caption.bold())
                                        .foregroundStyle(.primary)
                                }
                                if totals.income > 0 {
                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text(L10n.tr("Income", lang: appLanguage))
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                        Text(isPrivacyMode ? "••••" : "+\(totals.income.formattedCurrency(defaultCurrency))")
                                            .font(.caption.bold())
                                            .foregroundStyle(.green)
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .padding(.horizontal)
                    }
                    
                    if transactions.isEmpty {
                        ContentUnavailableView(
                            L10n.tr("No Data Yet", lang: appLanguage),
                            systemImage: "chart.bar.xaxis",
                            description: Text(L10n.tr("Log your daily expenses and income to see detailed financial trends and analytics.", lang: appLanguage))
                        )
                        .padding(.top, 40)
                    } else if periodTransactions.isEmpty && selectedReport != .monthlyPacing {
                        ContentUnavailableView {
                            Label(L10n.tr("No Data in This Period", lang: appLanguage), systemImage: "calendar.badge.exclamationmark")
                        } description: {
                            Text(L10n.tr("No transactions were logged during the selected time range.", lang: appLanguage))
                        } actions: {
                            Button(L10n.tr("View All Time", lang: appLanguage)) {
                                selectedPeriodRaw = AnalyticsTimePeriod.allTime.rawValue
                            }
                            .buttonStyle(.bordered)
                        }
                        .padding(.top, 32)
                    } else {
                        // Render the Selected Modular Report
                        switch selectedReport {
                        case .dayOfWeek:
                            DayOfWeekReportView(transactions: periodTransactions, currency: defaultCurrency)
                        case .monthlyPacing:
                            MonthlyPacingReportView(
                                transactions: transactions,
                                budget: monthlyBudget,
                                currency: defaultCurrency,
                                referenceMonth: selectedPeriod.pacingReferenceMonth()
                            )
                        case .cashFlow:
                            CashFlowReportView(transactions: periodTransactions, currency: defaultCurrency)
                        case .paymentMethods:
                            PaymentMethodsReportView(transactions: periodTransactions, currency: defaultCurrency)
                        case .topMerchants:
                            TopMerchantsReportView(transactions: periodTransactions, currency: defaultCurrency)
                        case .categories:
                            CategoryBreakdownReportView(
                                transactions: periodTransactions,
                                currency: defaultCurrency,
                                budgetMonthMultiplier: selectedPeriod.budgetMonthMultiplier()
                            )
                        }
                    }
                }
                .padding(.bottom, 16)
            }
            .appPullToRefresh()
            .background(Color(.systemGroupedBackground))
            .navigationTitle(L10n.tr("Analytics", lang: appLanguage))
            #if DEBUG
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if transactions.isEmpty {
                        Button {
                            withAnimation {
                                loadSampleData()
                            }
                        } label: {
                            Label(L10n.tr("Add Sample Data", lang: appLanguage), systemImage: "sparkles")
                        }
                        .lineLimit(1)
                    }
                }
            }
            #endif
        }
    }
    
    #if DEBUG
    private func loadSampleData() {
        SampleDataSeeder.seedAll(context: modelContext)
        let existingCategories = (try? modelContext.fetch(FetchDescriptor<CategoryItem>())) ?? []
        let existingMethods = (try? modelContext.fetch(FetchDescriptor<PaymentMethodItem>())) ?? []
        let categoryMap = Dictionary(uniqueKeysWithValues: existingCategories.map { ($0.name, $0) })
        let methodMap = Dictionary(uniqueKeysWithValues: existingMethods.map { ($0.name, $0) })
        
        let calendar = Calendar.current
        let now = Date()
        func dateAgo(days: Int, hour: Int = 13, minute: Int = 30) -> Date {
            var date = calendar.date(byAdding: .day, value: -days, to: now) ?? now
            date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: date) ?? date
            return date
        }
        
        struct SeedItem {
            let daysAgo: Int
            let hour: Int
            let amount: Double
            let type: TransactionType
            let categoryName: String
            let paymentMethodName: String
            let merchant: String
            let notes: String
        }
        
        let seeds: [SeedItem] = [
            SeedItem(daysAgo: 1, hour: 9, amount: 35000.0, type: .income, categoryName: "Other", paymentMethodName: "Bank Transfer / FPS", merchant: "Tech Corp Ltd", notes: "Monthly Salary"),
            SeedItem(daysAgo: 0, hour: 8, amount: 18.5, type: .expense, categoryName: "Transport", paymentMethodName: "Octopus", merchant: "MTR", notes: "Commute to Central"),
            SeedItem(daysAgo: 0, hour: 9, amount: 46.0, type: .expense, categoryName: "Dining", paymentMethodName: "Apple Pay", merchant: "Starbucks", notes: "Oat flat white"),
            SeedItem(daysAgo: 1, hour: 12, amount: 185.0, type: .expense, categoryName: "Groceries", paymentMethodName: "Apple Pay", merchant: "Don Don Donki", notes: "Japanese snacks")
        ]
        
        for seed in seeds {
            let cat = categoryMap[seed.categoryName]
            let pm = methodMap[seed.paymentMethodName]
            let date = dateAgo(days: seed.daysAgo, hour: seed.hour)
            let item = TransactionItem(
                timestamp: date,
                amount: seed.amount,
                currency: "HKD",
                merchant: seed.merchant,
                notes: seed.notes,
                type: seed.type,
                category: cat,
                paymentMethod: pm
            )
            modelContext.insert(item)
        }
        AppDataStore.saveContext(modelContext)
        AccountBalanceManager.shared.recalculateBalances(context: modelContext)
        WidgetSyncManager.shared.syncWidget(context: modelContext)
    }
    #endif
}
