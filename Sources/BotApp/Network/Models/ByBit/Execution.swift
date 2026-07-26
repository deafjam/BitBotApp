//
//  Execution.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 14.07.2026.
//

import Foundation

struct Execution: Sendable {
    
    let id: String
    let symbol: String
    let side: String
    let price: Double
    let qty: Double
    let fee: Double
    let pnl: Double
}
