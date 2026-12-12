import WidgetKit
import SwiftUI

struct FinancialEntry: TimelineEntry {
    let date: Date
    let spentThisMonth: Double
    let monthlyBudget: Double
    let remainingBudget: Double
    let currency: String
    let isPrivacyMode: Bool
}

private enum WidgetNumberFormatting {
    static let twoDecimal: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","
        formatter.decimalSeparator = "."
        formatter.usesGroupingSeparator = true
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter
    }()
    
    static let integer: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","
        formatter.decimalSeparator = "."
        formatter.usesGroupingSeparator = true
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 0
        return formatter
    }()
    
    static func currency(_ amount: Double, code: String, decimals: Bool = true) -> String {
        let formatter = decimals ? twoDecimal : integer
        let formatted = formatter.string(from: NSNumber(value: amount)) ?? String(format: decimals ? "%.2f" : "%.0f", amount)
        return "\(code) \(formatted)"
    }
}

struct FinancialTimelineProvider: TimelineProvider {
    private let appGroupIdentifier = "group.com.financialtracker.app"

    func placeholder(in context: Context) -> FinancialEntry {
        FinancialEntry(date: Date(), spentThisMonth: 4250.0, monthlyBudget: 15000.0, remainingBudget: 10750.0, currency: "HKD", isPrivacyMode: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (FinancialEntry) -> ()) {
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }
        if let sharedDefaults = UserDefaults(suiteName: appGroupIdentifier),
           sharedDefaults.object(forKey: "widget_last_sync_time") != nil {
            completion(loadEntry(for: Date()))
        } else {
            completion(placeholder(in: context))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FinancialEntry>) -> ()) {
        let calendar = Calendar.current
        let now = Date()
        let entry = loadEntry(for: now)
        
        // Schedule next check every 15 minutes, or right at the start of next month if sooner
        let fifteenMinLater = calendar.date(byAdding: .minute, value: 15, to: now) ?? now.addingTimeInterval(900)
        var nextUpdate = fifteenMinLater
        if let startOfThisMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: now)),
           let startOfNextMonth = calendar.date(byAdding: .month, value: 1, to: startOfThisMonth),
           startOfNextMonth > now && startOfNextMonth < fifteenMinLater {
            nextUpdate = startOfNextMonth
        }
        
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        completion(timeline)
    }
    
    private func loadEntry(for now: Date) -> FinancialEntry {
        let calendar = Calendar.current
        var spent: Double = 0.0
        var budget: Double = 15000.0
        var currency: String = "HKD"
        var isPrivacy: Bool = false
        
        if let sharedDefaults = UserDefaults(suiteName: appGroupIdentifier) {
            let storedBudget = sharedDefaults.double(forKey: "widget_monthly_budget")
            if storedBudget > 0 { budget = storedBudget }
            currency = sharedDefaults.string(forKey: "widget_currency") ?? "HKD"
            isPrivacy = sharedDefaults.bool(forKey: "widget_privacy_mode")
            
            let lastSyncTimestamp = sharedDefaults.double(forKey: "widget_last_sync_time")
            if lastSyncTimestamp > 0 {
                let lastSyncDate = Date(timeIntervalSince1970: lastSyncTimestamp)
                // Automatically reset displayed monthly spend to 0 when a new calendar month starts
                if calendar.isDate(lastSyncDate, equalTo: now, toGranularity: .month) {
                    spent = sharedDefaults.double(forKey: "widget_spent_this_month")
                } else {
                    spent = 0.0
                }
            } else {
                spent = sharedDefaults.double(forKey: "widget_spent_this_month")
            }
        }
        
        let remaining = max(0, budget - spent)
        return FinancialEntry(
            date: now,
            spentThisMonth: spent,
            monthlyBudget: budget,
            remainingBudget: remaining,
            currency: currency,
            isPrivacyMode: isPrivacy
        )
    }
}

struct FinancialWidgetEntryView : View {
    var entry: FinancialTimelineProvider.Entry
    @Environment(\.widgetFamily) var family

    private var progressRatio: Double {
        entry.spentThisMonth / max(1, entry.monthlyBudget)
    }

    private var clampedProgress: Double {
        min(1.0, max(0.0, progressRatio))
    }

    private var roundedPercentage: Int {
        min(999, Int((progressRatio * 100.0).rounded()))
    }

    private var statusColor: Color {
        if progressRatio > 0.9 { return .red }
        if progressRatio > 0.75 { return .orange }
        return .blue
    }

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: clampedProgress) {
                Image(systemName: entry.isPrivacyMode ? "eye.slash.fill" : "creditcard.fill")
            } currentValueLabel: {
                Text(entry.isPrivacyMode ? "••%" : "\(roundedPercentage)%")
                    .font(.system(size: 10, weight: .bold))
            }
            .gaugeStyle(.accessoryCircular)
            
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text("Worthly Budget")
                    .font(.caption2.bold())
                if entry.isPrivacyMode {
                    Text("\(entry.currency) ••••")
                        .font(.subheadline.bold())
                } else if entry.spentThisMonth > entry.monthlyBudget {
                    let over = entry.spentThisMonth - entry.monthlyBudget
                    Text("\(WidgetNumberFormatting.currency(over, code: entry.currency, decimals: false)) over")
                        .font(.subheadline.bold())
                } else {
                    Text("\(WidgetNumberFormatting.currency(entry.remainingBudget, code: entry.currency, decimals: false)) left")
                        .font(.subheadline.bold())
                }
                ProgressView(value: clampedProgress)
            }
            
        default:
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Worthly", systemImage: entry.isPrivacyMode ? "eye.slash.fill" : "wallet.pass.fill")
                        .font(.caption.bold())
                        .foregroundStyle(statusColor)
                    Spacer()
                    Text(entry.isPrivacyMode ? "••%" : "\(roundedPercentage)%")
                        .font(.caption2.bold())
                        .foregroundStyle(progressRatio > 0.9 ? .red : .secondary)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.isPrivacyMode ? "\(entry.currency) ••••" : WidgetNumberFormatting.currency(entry.spentThisMonth, code: entry.currency, decimals: true))
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.75)
                        .lineLimit(1)
                    if entry.isPrivacyMode {
                        Text("Privacy Mode On")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    } else if entry.spentThisMonth > entry.monthlyBudget {
                        let over = entry.spentThisMonth - entry.monthlyBudget
                        Text("\(WidgetNumberFormatting.currency(over, code: entry.currency, decimals: false)) over budget")
                            .font(.caption)
                            .foregroundStyle(.red)
                            .lineLimit(1)
                    } else {
                        Text("\(WidgetNumberFormatting.currency(entry.remainingBudget, code: entry.currency, decimals: false)) remaining")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                
                ProgressView(value: clampedProgress)
                    .tint(statusColor)
            }
            .padding(12)
        }
    }
}

struct FinancialTrackerWidgets: Widget {
    let kind: String = "FinancialTrackerWidgets"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FinancialTimelineProvider()) { entry in
            FinancialWidgetEntryView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Worthly Budget")
        .description("Track your monthly budget and expenses at a glance.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}
