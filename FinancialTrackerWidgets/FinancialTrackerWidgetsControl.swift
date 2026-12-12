//
//  FinancialTrackerWidgetsControl.swift
//  WorthlyWidgets
//

import AppIntents
import SwiftUI
import WidgetKit

struct FinancialTrackerWidgetsControl: ControlWidget {
    static let kind: String = "com.bryan.FinancialTracker.FinancialTrackerWidgets"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(
            kind: Self.kind,
            provider: Provider()
        ) { isHidden in
            ControlWidgetToggle(
                "Worthly Privacy",
                isOn: isHidden,
                action: ToggleWorthlyPrivacyIntent()
            ) { hidden in
                Label(
                    hidden ? "Hidden" : "Visible",
                    systemImage: hidden ? "eye.slash.fill" : "eye.fill"
                )
            }
        }
        .displayName("Worthly Privacy Shield")
        .description("Instantly hide or reveal balances across Worthly and its widgets.")
    }
}

extension FinancialTrackerWidgetsControl {
    struct Provider: ControlValueProvider {
        var previewValue: Bool {
            false
        }

        func currentValue() async throws -> Bool {
            let sharedDefaults = UserDefaults(suiteName: "group.com.financialtracker.app")
            return sharedDefaults?.bool(forKey: "widget_privacy_mode") ?? false
        }
    }
}

struct ToggleWorthlyPrivacyIntent: SetValueIntent {
    static let title: LocalizedStringResource = "Toggle Worthly Privacy Mode"

    @Parameter(title: "Hide Balances")
    var value: Bool

    init() {}

    func perform() async throws -> some IntentResult {
        if let sharedDefaults = UserDefaults(suiteName: "group.com.financialtracker.app") {
            sharedDefaults.set(value, forKey: "widget_privacy_mode")
        }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
