//
//  MarketContext.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 27.07.2026.
//

struct MarketContext {
    
    let signal: SignalResult
    let timestamp: Int64
    let bid: Double
    let ask: Double
    let position: Position?
    let lastTradeTimeStamp: Int64
    let currentATR: Double? 
    
    var currentPrice: Double {
        guard let position = position else { return .zero }
        return position.side == .long ? bid : ask
    }
}
