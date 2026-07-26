//
//  TradeBuffer.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 14.06.2026.
//

import Foundation

final actor TradeBuffer {
    
    private var latestTrade: TradeUpdate?
    var trades: [TradeUpdate] = []
    private let capacity: Int
    private var head = 0
    
    init(capacity: Int = 4096) {
        self.capacity = capacity
        self.trades.reserveCapacity(capacity)
    }
    
    func append(_ trades: [TradeUpdate]) {
        latestTrade = trades.last
        
        for trade in trades {
            if trades.count < capacity {
                self.trades.append(trade)
            } else {
                self.trades[head] = trade
                head = (head + 1) % capacity
            }
        }
    }
    
    func getLast() -> TradeUpdate? {
        return latestTrade
    }
}
