//
//  Position 2.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 14.07.2026.
//


import Foundation

nonisolated struct Position: Sendable {
    
    enum Side: String, Sendable {
        case long
        case short
        
        var sign: Double { return self == .long ? 1.0 : -1.0 }
    }
    
    let symbol: String
    let side: Side
    let firstEntryPrice: Double
    var lastAdditionPrice: Double?
    var entryPrice: Double
    var bestPrice: Double = 0.0
    var qty: Double
    var stopPrice: Double = 0.0
    var unrealisedPnl: Double = 0.0
    
    var additions: Int = 0
    var lastAdditionAt: Int64 = 0
    
    var isTakeProfitTriggered: Bool = false 
}
