//
//  OrderBook.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 23.05.2026.
//

import Foundation

final actor OrderBook {
    
    private let bids: LadderSide
    private let asks: LadderSide
    
    public var lastBestBid: Int64?
    public var lastBestAsk: Int64?
    
    init(
        basePrice: Int64,
        tickSize: Int64,
        depth: Int64,
    ) {
        bids = LadderSide(
            direction: .bid,
            basePrice: basePrice,
            tickSize: tickSize,
            depth: depth
        )
        asks = LadderSide(
            direction: .ask,
            basePrice: basePrice,
            tickSize: tickSize,
            depth: depth
        )
    }
    
    public var bestBid: Int64? {
        bids.bestPrice()
    }
    
    public var bestAsk: Int64? {
        asks.bestPrice()
    }
    
    public func applyUpdate(bids: [Order], asks: [Order]) {
        for ask in asks {
            self.asks.update(price: ask.price, qty: ask.qty)
        }
        
        for bid in bids {
            self.bids.update(price: bid.price, qty: bid.qty)
        }
        
        lastBestBid = self.bids.bestPrice()
        lastBestAsk = self.asks.bestPrice()
        
        #if DEBUG
        if let bestBid = lastBestBid, let bestAsk = lastBestAsk, bestBid >= bestAsk {
            print("⚠️ Критическая ошибка: стакан пересекся! Bid: \(bestBid), Ask: \(bestAsk)")
        }
        #endif
    }
    
    func snapshotQty(
        bids bidPrices: [Int64],
        asks askPrices: [Int64]
    ) -> ([Int64], [Int64]) {
        let bidQtys = bidPrices.map {
            bids.qty(at: $0)
        }
        
        let askQtys = askPrices.map {
            asks.qty(at: $0)
        }
        
        return (bidQtys, askQtys)
    }
    
    
    public func clear() {
        bids.clear()
        asks.clear()
    }
}

extension OrderBook {
    
    func imbalance(levels: Int = 10) async -> Double {
        let bestBid = bids.bestIndex
        let bestAsk = asks.bestIndex
        
        var bid = 0.0
        var ask = 0.0
        
        for i in 0..<levels {
            
            let weight = 1.0 / Double(i + 1)
            
            let bidIndex = Int(bestBid - Int64(i))
            if bidIndex >= 0 {
                bid += Double(bids.levels[bidIndex].qty) * weight
            }
            
            let askIndex = Int(bestAsk + Int64(i))
            if askIndex < asks.depth {
                ask += Double(asks.levels[askIndex].qty) * weight
            }
        }
        
        return (bid - ask) / max(bid + ask, 1)
    }
}

extension OrderBook {
 
    private func microprice() async -> Double? {
        guard
            let bestBidPrice = bestBid,
            let bestAskPrice = bestAsk
        else {
            return nil
        }
        
        let bidQty = Double(bids.qty(at: bestBidPrice))
        let askQty = Double(asks.qty(at: bestAskPrice))
        
        let bidPrice = Double(bestBidPrice)
        let askPrice = Double(bestAskPrice)
        
        let total = bidQty + askQty
        
        guard total > 0 else { return nil }
        
        return (askPrice * bidQty + bidPrice * askQty) / total
    }
    
    public func microprice() async -> Double {
        guard
            let bid = bestBid,
            let ask = bestAsk,
            let micro = await microprice()
        else {
            return 0
        }
        
        let mid = Double(bid + ask) * 0.5
        let halfSpread = Double(ask - bid) * 0.5
        guard halfSpread > 0 else { return 0 }
        let signal = (micro - mid) / halfSpread
        return max(-1, min(signal, 1))
    }
}
