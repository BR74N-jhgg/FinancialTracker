//
//  DashboardMiniSnapshots.swift
//  Worthly
//

import Foundation
import SwiftUI
import Charts

// MARK: - Models for Dashboard Snapshots (Swift 6 Top-Level Sendable Types)

public struct TrendPoint: Identifiable, Equatable, Sendable {
    public var id: Int { day }
    public let day: Int
    public let amount: Double
    
    public init(day: Int, amount: Double) {
        self.day = day
        self.amount = amount
    }
}

public struct DashboardDayItem: Identifiable, Equatable, Sendable {
    public var id: Int { day }
    public let day: Int
    public let name: String
    public let total: Double
    
    public init(day: Int, name: String, total: Double) {
        self.day = day
        self.name = name
        self.total = total
    }
}

public struct DashboardFlowBar: Identifiable, Equatable, Sendable {
    public var id: String { label }
    public let label: String
    public let amount: Double
    public let isIncome: Bool
    
    public var color: Color {
        isIncome ? .green : .red
    }
    
    public init(label: String, amount: Double, isIncome: Bool) {
        self.label = label
        self.amount = amount
        self.isIncome = isIncome
    }
}

public struct DashboardCatShare: Identifiable, Equatable, Sendable {
    public var id: String { name }
    public let name: String
    public let colorHex: String
    public let total: Double
    public let monthlyBudget: Double?
    
    public init(name: String, colorHex: String, total: Double, monthlyBudget: Double? = nil) {
        self.name = name
        self.colorHex = colorHex
        self.total = total
        self.monthlyBudget = monthlyBudget
    }
}

public struct DashboardMethodItem: Identifiable, Equatable, Sendable {
    public var id: String { name }
    public let name: String
    public let colorHex: String
    public let total: Double
    
    public init(name: String, colorHex: String, total: Double) {
        self.name = name
        self.colorHex = colorHex
        self.total = total
    }
}

public struct DashboardMerchantItem: Identifiable, Equatable, Sendable {
    public var id: String { name }
    public let name: String
    public let total: Double
    
    public init(name: String, total: Double) {
        self.name = name
        self.total = total
    }
}

public struct DashboardMetricsSnapshot: Equatable, Sendable {
    public let key: Int
    public let totalSpentThisMonth: Double
    public let monthlyTrendData: [TrendPoint]
    public let dayOfWeek: [DashboardDayItem]
    public let cashFlow: [DashboardFlowBar]
    public let categories: [DashboardCatShare]
    public let categoryBudgetAlerts: [DashboardCatShare]
    public let paymentMethods: [DashboardMethodItem]
    public let topMerchants: [DashboardMerchantItem]
    
    public init(
        key: Int,
        totalSpentThisMonth: Double,
        monthlyTrendData: [TrendPoint],
        dayOfWeek: [DashboardDayItem],
        cashFlow: [DashboardFlowBar],
        categories: [DashboardCatShare],
        categoryBudgetAlerts: [DashboardCatShare] = [],
        paymentMethods: [DashboardMethodItem],
        topMerchants: [DashboardMerchantItem]
    ) {
        self.key = key
        self.totalSpentThisMonth = totalSpentThisMonth
        self.monthlyTrendData = monthlyTrendData
        self.dayOfWeek = dayOfWeek
        self.cashFlow = cashFlow
        self.categories = categories
        self.categoryBudgetAlerts = categoryBudgetAlerts
        self.paymentMethods = paymentMethods
        self.topMerchants = topMerchants
    }
}

// MARK: - Mini Snapshots
public struct MiniDayOfWeekSnapshot: View {
    let data: [DashboardDayItem]
    
    public init(data: [DashboardDayItem]) {
        self.data = data
    }
    
    public var body: some View {
        Chart(data) { item in
            BarMark(
                x: .value("Day", item.name),
                y: .value("Amount", item.total)
            )
            .foregroundStyle(Color.blue.gradient)
            .cornerRadius(4)
        }
        .frame(height: 120)
    }
}

public struct MiniCashFlowSnapshot: View {
    let data: [DashboardFlowBar]
    
    public init(data: [DashboardFlowBar]) {
        self.data = data
    }
    
    public var body: some View {
        VStack(spacing: 8) {
            Chart(data) { item in
                BarMark(
                    x: .value("Type", item.label),
                    y: .value("Amount", item.amount)
                )
                .foregroundStyle(item.color.gradient)
                .cornerRadius(4)
            }
            .frame(height: 110)
        }
    }
}

public struct MiniCategorySnapshot: View {
    let data: [DashboardCatShare]
    let currency: String
    var isPrivacyMode: Bool = false
    
    public init(data: [DashboardCatShare], currency: String, isPrivacyMode: Bool = false) {
        self.data = data
        self.currency = currency
        self.isPrivacyMode = isPrivacyMode
    }
    
    public var body: some View {
        if data.isEmpty {
            HStack {
                Spacer()
                Text("No category data this month")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 36)
                Spacer()
            }
        } else {
            HStack(spacing: 16) {
                Chart(data) { item in
                    SectorMark(
                        angle: .value("Amount", item.total),
                        innerRadius: .ratio(0.6),
                        angularInset: 1.5
                    )
                    .foregroundStyle(Color(hex: item.colorHex))
                }
                .frame(width: 100, height: 100)
                
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(data) { item in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(Color(hex: item.colorHex))
                                    .frame(width: 8, height: 8)
                                Text(item.name)
                                    .font(.caption)
                                    .lineLimit(1)
                                Spacer()
                                if let cap = item.monthlyBudget, cap > 0 {
                                    let isOver = item.total > cap
                                    Text(
                                        isPrivacyMode
                                        ? "•••• / ••••"
                                        : String(format: "%@ %.0f / %.0f", currency, item.total, cap)
                                    )
                                    .font(.caption.bold())
                                    .foregroundStyle(isOver ? .red : .primary)
                                    .lineLimit(1)
                                } else {
                                    Text(isPrivacyMode ? "••••" : String(format: "%@ %.0f", currency, item.total))
                                        .font(.caption.bold())
                                        .lineLimit(1)
                                }
                            }
                            
                            if let cap = item.monthlyBudget, cap > 0 {
                                let ratio = item.total / cap
                                let tintColor: Color = ratio > 1.0 ? .red : (ratio > 0.8 ? .orange : Color(hex: item.colorHex))
                                ProgressView(value: min(1.0, max(0.0, ratio)))
                                    .tint(tintColor)
                                    .scaleEffect(x: 1.0, y: 0.75, anchor: .center)
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }
}

public struct MiniPaymentMethodSnapshot: View {
    let data: [DashboardMethodItem]
    
    public init(data: [DashboardMethodItem]) {
        self.data = data
    }
    
    public var body: some View {
        if data.isEmpty {
            HStack {
                Spacer()
                Text("No payment activity this month")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 36)
                Spacer()
            }
        } else {
            VStack(spacing: 8) {
                Chart(data) { item in
                    BarMark(
                        x: .value("Amount", item.total),
                        y: .value("Method", item.name)
                    )
                    .foregroundStyle(Color(hex: item.colorHex).gradient)
                    .cornerRadius(4)
                }
                .frame(height: 110)
            }
        }
    }
}

public struct MiniTopMerchantsSnapshot: View {
    let data: [DashboardMerchantItem]
    
    public init(data: [DashboardMerchantItem]) {
        self.data = data
    }
    
    public var body: some View {
        if data.isEmpty {
            HStack {
                Spacer()
                Text("No merchant spending this month")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 36)
                Spacer()
            }
        } else {
            Chart(data) { item in
                BarMark(
                    x: .value("Amount", item.total),
                    y: .value("Merchant", item.name)
                )
                .foregroundStyle(Color.indigo.gradient)
                .cornerRadius(4)
            }
            .frame(height: 110)
        }
    }
}

// MARK: - Circular Progress Helper
public struct CircularProgressView: View {
    public let progress: Double
    
    public init(progress: Double) {
        self.progress = progress
    }
    
    public var body: some View {
        ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.18), lineWidth: 6)
            
            Circle()
                .trim(from: 0.0, to: CGFloat(min(progress, 1.0)))
                .stroke(
                    progress > 0.9 ? Color.red : (progress > 0.75 ? Color.orange : Color.blue),
                    style: StrokeStyle(lineWidth: 6, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.6), value: progress)
            
            Text(String(format: "%.0f%%", progress * 100))
                .font(.caption2.bold())
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
    }
}
