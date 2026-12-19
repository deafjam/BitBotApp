//
//  OFICalculator.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 23.05.2026.
//

import Foundation

struct OFIBucket {
    
    var second: Int64
    var value: Int64
}

/// Order Flow Imbalance calculator
final actor OFICalculator {
    
    private var buckets: [OFIBucket] = []
    private let capacity = 6
    private let orderBook: OrderBook
    private let maxDistance: Int64
    
    private var lastBestBid: Int64?
    private var lastBestAsk: Int64?
    
    private var scale: Double = 1
    private let alpha = 0.02
    
    private let minVolumeUSD: Int64
    
    init(
        orderBook: OrderBook,
        maxDistance: Int64 = 500,
        minVolumeUSD: Int64 = 500,
        scale: Scale
    ) {
        self.buckets.reserveCapacity(capacity)
        self.orderBook = orderBook
        self.maxDistance = maxDistance
        self.minVolumeUSD = minVolumeUSD * Int64(scale.priceScale) * Int64(scale.qtyScale)
    }
    
    @inline(__always)
    func update(bids: [Order], asks: [Order], eventTime: Int64) async {
        guard
            let bestBid = await orderBook.bestBid,
            let bestAsk = await orderBook.bestAsk
        else {
            return
        }
        
        let (oldBidQtys, oldAskQtys) = await orderBook.snapshotQty(bids: bids.map(\.price), asks: asks.map(\.price))
        
        let midPrice = (bestBid + bestAsk) / 2
        var ofiDelta: Int64 = 0
        
        for (bid, oldQty) in zip(bids, oldBidQtys) {
            guard abs(bid.price - midPrice) <= maxDistance else { continue }
            
            let currentVolumeScaled = bid.price * bid.qty
            let oldVolumeScaled = bid.price * oldQty
            guard currentVolumeScaled >= minVolumeUSD || oldVolumeScaled >= minVolumeUSD else { continue }
            
            if let prevBid = lastBestBid {
                if bid.price > prevBid {
                    // Цена уровня выше предыдущего лучшего бида -> чистый приток спроса
                    ofiDelta += bid.qty
                } else if bid.price < prevBid {
                    // Цена уровня ниже -> старый объем ушел (негативный фактор для спроса)
                    ofiDelta -= oldQty
                } else {
                    // Цена не изменилась -> стандартная дельта объема
                    ofiDelta += (bid.qty - oldQty)
                }
            } else {
                ofiDelta += (bid.qty - oldQty)
            }
        }
        
        for (ask, oldQty) in zip(asks, oldAskQtys) {
            guard abs(ask.price - midPrice) <= maxDistance else { continue }
            
            let currentVolumeScaled = ask.price * ask.qty
            let oldVolumeScaled = ask.price * oldQty
            guard currentVolumeScaled >= minVolumeUSD || oldVolumeScaled >= minVolumeUSD else { continue }
            
            if let prevAsk = lastBestAsk {
                if ask.price < prevAsk {
                    // Цена предложения упала -> агрессивное давление продаж
                    ofiDelta -= ask.qty
                } else if ask.price > prevAsk {
                    // Цена предложения выросла -> продавцы отступили/сняли лимиты
                    ofiDelta += oldQty
                } else {
                    // Цена не изменилась -> стандартная дельта (рост асков уменьшает OFI)
                    ofiDelta -= (ask.qty - oldQty)
                }
            } else {
                ofiDelta -= (ask.qty - oldQty)
            }
        }
        
        lastBestBid = bestBid
        lastBestAsk = bestAsk
        
        add(timestamp: eventTime, delta: ofiDelta)
        updateScale(with: ofiDelta)
    }
    
    private func updateScale(with delta: Int64) {
        let value = Double(abs(delta))
        scale += alpha * (value - scale)
    }
    
    private func sumLastSeconds(count: Int64, now: Int64) -> Int64 {
        let targetSecond = (now / 1000) - count + 1
        var total: Int64 = 0
        
        // Идем с конца массива (самые свежие бакеты) — это намного быстрее
        for bucket in buckets.reversed() {
            if bucket.second >= targetSecond {
                total += bucket.value
            } else {
                break // Так как бакеты упорядочены по времени, дальше идти нет смысла
            }
        }
        return total
    }

    @inline(__always)
    public func normalizedOfi(count: Int64, now: Int64) -> Double {
        return normalize(sumLastSeconds(count: count, now: now))
    }

    private func normalize(_ value: Int64) -> Double {
        return Foundation.tanh(Double(value) / max(scale * 5, 1))
    }
    
    private func add(timestamp: Int64, delta: Int64) {
        let second = timestamp / 1000
        if let last = buckets.last,
           last.second == second {
            buckets[buckets.count - 1].value += delta
            return
        }
        
        buckets.append(OFIBucket(second: second, value: delta))
        
        if buckets.count > capacity {
            buckets.removeFirst()
        }
    }
}
