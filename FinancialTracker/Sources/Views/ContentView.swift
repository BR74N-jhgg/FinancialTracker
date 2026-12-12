//
//  ContentView.swift
//  Worthly
//

import SwiftUI
import SwiftData

public struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("app_language") private var appLanguage: String = "en"
    @AppStorage("has_completed_initial_demo_setup_v3") private var hasCompletedInitialSetup: Bool = false
    
    @State private var selectedTab: Int = 0
    @State private var isLoadingScreenVisible: Bool = true
    @State private var storeError: String? = AppDataStore.storeLoadError
    
    public init() {}
    
    public var body: some View {
        ZStack {
            if let errorMessage = storeError {
                ContentUnavailableView {
                    Label(L10n.tr("Couldn't open your data", lang: appLanguage), systemImage: "exclamationmark.triangle.fill")
                } description: {
                    Text(errorMessage)
                } actions: {
                    Button(L10n.tr("Retry", lang: appLanguage)) {
                        if AppDataStore.reloadContainer() {
                            let freshContext = AppDataStore.sharedModelContainer.mainContext
                            storeError = nil
                            seedDefaultsIfNeeded(context: freshContext)
                            AppDataStore.runOneTimeAutoLogMigrationIfNeeded(context: freshContext)
                            RecurringPaymentManager.shared.processDueRecurringPayments(context: freshContext)
                            WidgetSyncManager.shared.syncWidget(context: freshContext)
                        } else {
                            storeError = AppDataStore.storeLoadError
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else {
            // Main App Navigation
            TabView(selection: $selectedTab) {
                DashboardView(onNavigateToAnalytics: {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        selectedTab = 2
                    }
                })
                .tabItem {
                    Label(L10n.tr("Dashboard", lang: appLanguage), systemImage: "chart.bar.xaxis")
                }
                .tag(0)
                .gesture(swipeGesture(currentTab: 0))
                
                TransactionListView()
                    .tabItem {
                        Label(L10n.tr("Transactions", lang: appLanguage), systemImage: "list.bullet.rectangle.portrait")
                    }
                    .tag(1)
                
                AnalyticsView()
                    .tabItem {
                        Label(L10n.tr("Analytics", lang: appLanguage), systemImage: "chart.pie.fill")
                    }
                    .tag(2)
                    .gesture(swipeGesture(currentTab: 2))
                
                SettingsView()
                    .tabItem {
                        Label(L10n.tr("Settings", lang: appLanguage), systemImage: "gearshape.fill")
                    }
                    .tag(3)
                    .gesture(swipeGesture(currentTab: 3))
            }
            .modelContainer(AppDataStore.sharedModelContainer)
            }
            
            // Initial Launch & Loading Screen
            if isLoadingScreenVisible {
                LoadingScreenView()
                    .transition(.opacity.combined(with: .scale(scale: 1.03)))
                    .zIndex(100)
            }
        }
        .environment(\.locale, Locale(identifier: appLanguage))
        .task {
            storeError = AppDataStore.storeLoadError
            guard storeError == nil else {
                isLoadingScreenVisible = false
                return
            }
            // 1. Initialize local SwiftData defaults, one-time migration, recurring rules, balances, and widgets (9.1-1 & 9.2-6)
            seedDefaultsIfNeeded()
            AppDataStore.runOneTimeAutoLogMigrationIfNeeded(context: modelContext)
            RecurringPaymentManager.shared.processDueRecurringPayments(context: modelContext)
            AccountBalanceManager.shared.recalculateBalances(context: modelContext)
            WidgetSyncManager.shared.syncWidget(context: modelContext)
            
            // 2. Display smooth launch transition (~950ms)
            try? await Task.sleep(nanoseconds: 950_000_000)
            
            withAnimation(.easeInOut(duration: 0.45)) {
                isLoadingScreenVisible = false
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active, storeError == nil {
                RecurringPaymentManager.shared.processDueRecurringPayments(context: modelContext)
            }
        }
    }
    
    // Smooth horizontal swipe gesture to switch between pages
    private func swipeGesture(currentTab: Int) -> some Gesture {
        DragGesture(minimumDistance: 35, coordinateSpace: .local)
            .onEnded { value in
                let horizontal = value.translation.width
                let vertical = value.translation.height
                guard abs(horizontal) > abs(vertical) * 1.5, abs(horizontal) > 45 else { return }
                if horizontal < 0 {
                    if currentTab < 3 {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            selectedTab = currentTab + 1
                        }
                    }
                } else if horizontal > 0 {
                    if currentTab > 0 {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            selectedTab = currentTab - 1
                        }
                    }
                }
            }
    }
    
    private func seedDefaultsIfNeeded(context: ModelContext? = nil) {
        // Runs ONCE on first launch: seeds default Categories and Accounts.
        guard !hasCompletedInitialSetup else { return }
        SampleDataSeeder.seedAll(context: context ?? modelContext)
        hasCompletedInitialSetup = true
    }
}
