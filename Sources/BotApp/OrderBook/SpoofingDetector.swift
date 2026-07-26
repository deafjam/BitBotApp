//
//  SpoofingDetector.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 30.06.2026.
//

import Foundation

struct SpoodOrder {
    
    let timestap: Int64
    let side: Side
    let price: Int64
    
    var qty: Int64
}

final actor SpoofingDetector {
    
    private var orders: [Int64: SpoodOrder] = [:]
    
    private let minSpoofQty: Int64 = 500//_000
    private let maxLifetime: Int64 = 300//_000
    
    private var buyScore: Double = 0
    private var sellScore: Double = 0
    private var lasDecayTimestamp: Int64 = 0
    
    private let tradeBuffer: TradeBuffer
    
    init(tradeBuffer: TradeBuffer) {
        self.tradeBuffer = tradeBuffer
    }
    
    public func update(
        bids: [Order],
        asks: [Order],
        eventTime: Int64
    ) async {
        decay(now: eventTime)
        for order in bids {
            await process(
                side: .buy,
                price: order.price,
                qty: order.qty,
                timestamp: eventTime
            )
        }
        
        for order in asks {
            await process(
                side: .sell,
                price: order.price,
                qty: order.qty,
                timestamp: eventTime
            )
        }
    }
    
    public func score() -> Double {
        max(-1, min(buyScore - sellScore, 1))
    }
    
    private func decay(now: Int64) {
        guard
            lasDecayTimestamp != 0
        else {
            lasDecayTimestamp = now
            return
        }
        
        let dt = Double(now - lasDecayTimestamp)
        
        let factor = exp(-dt / 1000)
        buyScore *= factor
        sellScore *= factor
        lasDecayTimestamp = now
        
    }
    
    private func process(
        side: Side,
        price: Int64,
        qty: Int64,
        timestamp: Int64
    ) async {
        let key = side == .buy ? price : -price
        if qty >= minSpoofQty {
            orders[key] = SpoodOrder(
                timestap: timestamp,
                side: side,
                price: price,
                qty: qty
            )
            return
        }
        
        guard
            qty == 0,
            let old = orders.removeValue(forKey: key)
        else {
            return
        }
        
        let lifetime = timestamp - old.timestap
        
        guard lifetime <= maxLifetime else { return }
        
        let traded = await tradedVolume(
            side: side,
            price: price,
            from: old.timestap,
            to: timestamp
        )
        
        let executionRatio = Double(traded) / Double(max(old.qty, 1))
        let removedRatio = 1.0 - executionRatio
        
        let lidetimeRatio = max(0, 1 - Double(lifetime) / Double(maxLifetime))
        
        let sizeRatio = min(Double(old.qty) / Double(minSpoofQty * 5), 1)
        
        let score = removedRatio
            * lidetimeRatio
            * sizeRatio
        
        if side == .buy {
            sellScore += score
        } else {
            buyScore += score
        }
    }
        
    private func tradedVolume(
        side: Side,
        price: Int64,
        from: Int64,
        to: Int64
    ) async -> Int64 {
        var volume: Int64 = 0
        for trade in await tradeBuffer.trades where trade.timestamp >= from && trade.timestamp <= to && trade.side == side {
            volume += trade.qty
        }
        return volume
    }
}
