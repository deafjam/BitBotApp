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
    
    let id: String
    let symbol: String
    let side: Side
    var entryPrice: Double
    var bestPrice: Double = 0.0
    var qty: Double
    var stopPrice: Double = 0.0
    var unrealisedPnl: Double = 0.0
    let openedTimestamp: Int64
    
    let firstEntryPrice: Double
    var additions: Int = 0
    var lastAdditionAt: Int64 = 0
    var lastAdditionPrice: Double?
    
    var isTakeProfitTriggered: Bool = false 
}
