//
//  DeltaTrades.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 15.06.2026.
//

import Foundation

nonisolated struct DeltaBucket {
    
    var second: Int64
    var buy: Int64
    var sell: Int64
    
    var delta: Int64 { return buy - sell }
}

final actor DeltaTrades {
    
    private let capacity: Int = 6
    private var buckets: [DeltaBucket] = []
    private var scale: Double = 1
    private let alpha = 0.02
    
    init() {
        self.buckets.reserveCapacity(capacity)
    }
    
    @inline(__always)
    func update(_ trades: [TradeUpdate]) {
        for trade in trades {
            let second = trade.timestamp / 1000
            if let last = buckets.last, last.second == second {
                if case .buy = trade.side {
                    buckets[buckets.count - 1].buy += trade.qty
                } else {
                    buckets[buckets.count - 1].sell += trade.qty
                }
                return
            }
            
            var bucket = DeltaBucket(
                second: second,
                buy: 0,
                sell: 0
            )
            
            if trade.side == .buy {
                bucket.buy = trade.qty
            } else {
                bucket.sell = trade.qty
            }
            
            buckets.append(bucket)
            
            if buckets.count > capacity {
                buckets.removeFirst()
            }
        }
    }
    
    @inline(__always)
    func normilizedDelta(last seconds: Int64, now: Int64) async -> Double {
        normalize(sumLastSeconds(seconds, now: now))
    }
    
    @inline(__always)
    private func sumLastSeconds(
        _ count: Int64,
        now: Int64
    ) -> Int64 {
        let target = now / 1000 - count + 1
        var total: Int64 = 0
        for bucket in buckets.reversed() {
            guard bucket.second >= target else { break }
            total += bucket.delta
        }
        
        return total
    }
    
    @inline(__always)
    private func normalize(_ value: Int64) -> Double {
        let absValue = Double(abs(value))
        scale += alpha * (absValue - scale)
        return tanh(Double(value) / max(scale, 1))
    }
}
