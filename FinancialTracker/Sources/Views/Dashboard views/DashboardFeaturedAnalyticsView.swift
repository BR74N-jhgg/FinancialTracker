//
//  DashboardFeaturedAnalyticsView.swift
//  Worthly
//

import Foundation
import SwiftUI
import Charts

// MARK: - Featured Analytics Snapshot Section on Dashboard
public struct DashboardFeaturedAnalyticsView: View {
    @Binding public var activeSnapshot: String
    public let dayOfWeek: [DashboardDayItem]
    public let cashFlow: [DashboardFlowBar]
    public let categories: [DashboardCatShare]
    public let categoryBudgetAlerts: [DashboardCatShare]
    public let paymentMethods: [DashboardMethodItem]
    public let topMerchants: [DashboardMerchantItem]
    public let defaultCurrency: String
    public let appLanguage: String
    public let isPrivacyMode: Bool
    public var onNavigateToAnalytics: (() -> Void)?

    public init(
        activeSnapshot: Binding<String>,
        dayOfWeek: [DashboardDayItem],
        cashFlow: [DashboardFlowBar],
        categories: [DashboardCatShare],
        categoryBudgetAlerts: [DashboardCatShare] = [],
        paymentMethods: [DashboardMethodItem],
        topMerchants: [DashboardMerchantItem],
        defaultCurrency: String,
        appLanguage: String,
        isPrivacyMode: Bool = false,
        onNavigateToAnalytics: (() -> Void)? = nil
    ) {
        self._activeSnapshot = activeSnapshot
        self.dayOfWeek = dayOfWeek
        self.cashFlow = cashFlow
        self.categories = categories
        self.categoryBudgetAlerts = categoryBudgetAlerts
        self.paymentMethods = paymentMethods
        self.topMerchants = topMerchants
        self.defaultCurrency = defaultCurrency
        self.appLanguage = appLanguage
        self.isPrivacyMode = isPrivacyMode
        self.onNavigateToAnalytics = onNavigateToAnalytics
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.tr("Financial Breakdown", lang: appLanguage))
                    .font(.subheadline.bold())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
            }
            
            if !categoryBudgetAlerts.isEmpty, let topAlert = categoryBudgetAlerts.first, let cap = topAlert.monthlyBudget, cap > 0 {
                let isOver = topAlert.total > cap
                let pct = Int(((topAlert.total / cap) * 100).rounded())
                Button {
                    withAnimation(.spring(response: 0.3)) {
                        activeSnapshot = "categories"
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: isOver ? "exclamationmark.triangle.fill" : "bell.badge.fill")
                            .font(.caption)
                            .foregroundStyle(isOver ? .red : .orange)
                        
                        Text(
                            isOver
                            ? "\(topAlert.name): \(L10n.tr("Over Budget", lang: appLanguage)) (\(isPrivacyMode ? "••%" : "\(pct)%"))"
                            : "\(topAlert.name): \(isPrivacyMode ? "••%" : "\(pct)%") \(L10n.tr("of budget", lang: appLanguage))"
                        )
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        
                        if categoryBudgetAlerts.count > 1 {
                            Text("+\(categoryBudgetAlerts.count - 1)")
                                .font(.system(size: 10, weight: .bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background((isOver ? Color.red : Color.orange).opacity(0.15))
                                .foregroundStyle(isOver ? .red : .orange)
                                .clipShape(Capsule())
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background((isOver ? Color.red : Color.orange).opacity(0.10))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
            }
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    snapshotPill(title: L10n.tr("Day of Week", lang: appLanguage), key: "dayOfWeek", icon: "calendar")
                    snapshotPill(title: L10n.tr("Categories", lang: appLanguage), key: "categories", icon: "chart.pie.fill")
                    snapshotPill(title: L10n.tr("Cash Flow", lang: appLanguage), key: "cashFlow", icon: "arrow.left.arrow.right")
                    snapshotPill(title: L10n.tr("Payment Share", lang: appLanguage), key: "paymentMethods", icon: "creditcard.fill")
                    snapshotPill(title: L10n.tr("Top Merchants", lang: appLanguage), key: "topMerchants", icon: "building.2.fill")
                }
                .padding(.vertical, 2)
            }
            
            VStack(alignment: .leading, spacing: 10) {
                switch activeSnapshot {
                case "categories":
                    MiniCategorySnapshot(data: categories, currency: defaultCurrency, isPrivacyMode: isPrivacyMode)
                case "cashFlow":
                    MiniCashFlowSnapshot(data: cashFlow)
                case "paymentMethods":
                    MiniPaymentMethodSnapshot(data: paymentMethods)
                case "topMerchants":
                    MiniTopMerchantsSnapshot(data: topMerchants)
                default:
                    MiniDayOfWeekSnapshot(data: dayOfWeek)
                }
                
                Divider()
                    .padding(.top, 6)
                
                Button {
                    onNavigateToAnalytics?()
                } label: {
                    HStack {
                        Text(L10n.tr("View Full Analytics", lang: appLanguage))
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                    }
                    .foregroundStyle(.blue)
                    .padding(.top, 4)
                }
                .buttonStyle(.plain)
            }
            .padding()
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(color: Color.black.opacity(0.03), radius: 6, x: 0, y: 3)
        }
    }

    private func snapshotPill(title: String, key: String, icon: String) -> some View {
        Button {
            withAnimation(.spring(response: 0.3)) {
                activeSnapshot = key
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption2)
                Text(title)
                    .font(.caption.bold())
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(activeSnapshot == key ? Color.blue : Color(.tertiarySystemFill))
            .foregroundStyle(activeSnapshot == key ? .white : .primary)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
