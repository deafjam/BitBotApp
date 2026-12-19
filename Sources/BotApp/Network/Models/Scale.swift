//
//  Scale.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 31.05.2026.
//

import Foundation

nonisolated struct Scale: Sendable {
    
    let symbol: String
    let priceScale: Int
    let qtyScale: Int
    
    func scalePrice(_ value: String) -> Int64 {
        guard let decimalValue = Decimal(string: value) else { return 0 }
        let decimalScale = Decimal(priceScale)
        let result = decimalValue * decimalScale
        return (result as NSDecimalNumber).int64Value
    }
    
    func scaleQty(_ value: String) -> Int64 {
        guard let decimalValue = Decimal(string: value) else { return 0 }
        let decimalScale = Decimal(qtyScale)
        let result = decimalValue * decimalScale
        return (result as NSDecimalNumber).int64Value
    }
}
