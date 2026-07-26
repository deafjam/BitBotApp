//
//  TradeUpdate.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 14.06.2026.
//

import Foundation

nonisolated enum Side: Equatable, Sendable {
    case buy
    case sell
}

struct TradeUpdate: Sendable {
    
    let tradeId: Int64
    let price: Int64
    let qty: Int64
    let side: Side
    let timestamp: Int64
}
