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
    
    var currentPrice: Double {
        guard let position = position else { return .zero }
        return position.side == .long ? bid : ask
    }
}

extension MarketContext {
    /// Создает копию контекста с обновленным состоянием позиции
    func updating(position: Position?) -> MarketContext {
        return MarketContext(
            signal: signal,
            timestamp: timestamp,
            bid: bid,
            ask: ask,
            position: position,
            lastTradeTimeStamp: lastTradeTimeStamp
        )
    }
}
