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
    private var volumeHistory: [Int64] = []

    private let spoofMultiplier: Double = 3.0
    
    private let minSpoofQtyFloor: Int64 = 100
    private let maxLifetime: Int64 = 300 // 100–300 ms — агрессивный spoof 300–700 ms — обычный spoof
    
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
        updateVolumeStats(bids)
        updateVolumeStats(asks)
        
        let minSpoofQty = dynamicMinSpoofQty()
        
        // Будем собирать ключи ордеров, которые ПРИШЛИ в текущем стакане
        var currentPriceKeys = Set<Int64>()
        
        for order in bids {
            let key = order.price // Для лонга ключ — просто цена
            currentPriceKeys.insert(key)
            await process(
                side: .buy,
                price: order.price,
                qty: order.qty,
                timestamp: eventTime
            )
        }
        
        for order in asks {
            let key = -order.price // Для шорта ключ — отрицательная цена
            currentPriceKeys.insert(key)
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
        guard lasDecayTimestamp != 0 else {
            lasDecayTimestamp = now
            return
        }
        
        let dt = Double(now - lasDecayTimestamp)
        
        let factor = exp(-dt / 1000)
        buyScore *= factor
        sellScore *= factor
        lasDecayTimestamp = now
    }
    
    private func updateVolumeStats(_ orders: [Order]) {
        for order in orders {
            volumeHistory.append(order.qty)
        }

        if volumeHistory.count > 1000 {
            volumeHistory.removeFirst(
                volumeHistory.count - 1000
            )
        }
    }
    
    private func dynamicMinSpoofQty() -> Int64 {
        guard !volumeHistory.isEmpty else { return minSpoofQtyFloor }
        let sorted = volumeHistory.sorted()
        let index = Int(Double(sorted.count) * 0.95)
        let percentile = sorted[min(index, sorted.count - 1)]
        return max( minSpoofQtyFloor, Int64(Double(percentile) * spoofMultiplier))
    }
    
    private func process(
        side: Side,
        price: Int64,
        qty: Int64,
        timestamp: Int64
    ) async {
        let key = side == .buy ? price : -price

        // Заявка уже отслеживается
        if var old = orders[key] {
            // Максимальный объем, который был
            old.qty = max(old.qty, qty)
            orders[key] = old

            // Заявка еще существует
            guard qty == 0 else {
                return
            }

            // Исчезла — анализируем
            orders.removeValue(forKey: key)

            let lifetime = timestamp - old.timestap

            guard lifetime <= maxLifetime else {
                return
            }

            let traded = await tradedVolume(
                side: side == .buy ? .sell : .buy,
                price: price,
                from: old.timestap,
                to: timestamp
            )

            let executionRatio = min(Double(traded) / Double(max(old.qty, 1)), 1.0)

            let removedRatio = 1.0 - executionRatio

            let lifetimeRatio = 1.0 - Double(lifetime) / Double(maxLifetime)

            let sizeRatio = min(Double(old.qty) / Double(dynamicMinSpoofQty() * 5), 1.0)

            let score =
                removedRatio *
                lifetimeRatio *
                sizeRatio

            if side == .buy {
                sellScore += score
            } else {
                buyScore += score
            }

            return
        }

        // Начинаем отслеживать только большие заявки
        guard qty >= dynamicMinSpoofQty() else { return }

        orders[key] = SpoodOrder(
            timestap: timestamp,
            side: side,
            price: price,
            qty: qty
        )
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
