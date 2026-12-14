//
//  CategoryItem.swift
//  Worthly
//

import Foundation
import SwiftData

public typealias CategoryItem = WorthlySchemaV2.CategoryItem

// MARK: - Frozen V1 CategoryItem (1.3.0)
extension WorthlySchemaV1 {
    @Model
    public final class CategoryItem {
        public var id: UUID
        public var name: String
        public var iconName: String
        public var colorHex: String
        
        @Relationship(inverse: \WorthlySchemaV1.TransactionItem.category)
        public var transactions: [WorthlySchemaV1.TransactionItem]?
        
        public init(id: UUID = UUID(), name: String, iconName: String = "tag.fill", colorHex: String = "#007AFF") {
            self.id = id
            self.name = name
            self.iconName = iconName
            self.colorHex = colorHex
        }
    }
}

// MARK: - V2 CategoryItem (1.4.0 — Adds Optional Per-Category Monthly Budget)
extension WorthlySchemaV2 {
    @Model
    public final class CategoryItem {
        public var id: UUID
        public var name: String
        public var iconName: String
        public var colorHex: String
        /// Optional monthly spending budget cap in the user's base currency (Phase 2B)
        public var monthlyBudget: Double? = nil
        
        @Relationship(inverse: \WorthlySchemaV2.TransactionItem.category)
        public var transactions: [WorthlySchemaV2.TransactionItem]?
        
        public var activeMonthlyBudget: Double? {
            guard let budget = monthlyBudget, budget.isFinite, budget > 0 else { return nil }
            return budget
        }
        
        public init(
            id: UUID = UUID(),
            name: String,
            iconName: String = "tag.fill",
            colorHex: String = "#007AFF",
            monthlyBudget: Double? = nil
        ) {
            self.id = id
            self.name = name
            self.iconName = iconName
            self.colorHex = colorHex
            if let b = monthlyBudget, b.isFinite, b > 0 {
                self.monthlyBudget = b
            } else {
                self.monthlyBudget = nil
            }
        }
        
        public static let defaultCategories: [(name: String, icon: String, color: String)] = [
            ("Octopus", "wave.3.forward.circle.fill", "#FF9500"),
            ("Transport", "tram.fill", "#007AFF"),
            ("Dining", "fork.knife", "#FF9500"),
            ("Groceries", "cart.fill", "#34C759"),
            ("Shopping", "bag.fill", "#AF52DE"),
            ("Bills & Utilities", "bolt.fill", "#5856D6"),
            ("Entertainment", "tv.fill", "#FF2D55"),
            ("Health & Fitness", "heart.fill", "#FF3B30"),
            ("Other", "ellipsis.circle.fill", "#8E8E93")
        ]
    }
}
