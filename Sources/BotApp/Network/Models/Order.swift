//
//  Order.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 03.06.2026.
//

import Foundation

struct Order: Sendable {
    
    let price: Int64
    let qty: Int64
    
    nonisolated init(price: Int64, qty: Int64) {
        self.price = price
        self.qty = qty
    }
}
