//
//  OrderBook.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 23.05.2026.
//

import Foundation

final actor OrderBook {
    
    private var bids: LadderSide?
    private var asks: LadderSide?
    
    public var lastBestBid: Int64?
    public var lastBestAsk: Int64?
    
    init() {}
    
    public var bestBid: Int64? {
        bids?.bestPrice()
    }
    
    public var bestAsk: Int64? {
        asks?.bestPrice()
    }
    
    public func applySnapshot(bids: [Order], asks: [Order], tickSize: Int64, depth: Int64) {
        // Очищаем и берем фактические лучшие цены из пришедшего пакета
        let sortedBids = bids.sorted { $0.price > $1.price }
        guard let currentBestBid = sortedBids.first?.price else { return }
        let sharedBasePrice = currentBestBid - (depth / 2) * tickSize
        
        self.bids = LadderSide(direction: .bid, basePrice: sharedBasePrice, tickSize: tickSize, depth: depth)
        self.asks = LadderSide(direction: .ask, basePrice: sharedBasePrice, tickSize: tickSize, depth: depth)
        
        // Заполняем данными
        for ask in asks { self.asks?.update(price: ask.price, qty: ask.qty) }
        for bid in bids { self.bids?.update(price: bid.price, qty: bid.qty) }
        
        self.lastBestBid = self.bids?.bestPrice()
        self.lastBestAsk = self.asks?.bestPrice()
    }
    
    public func applyUpdate(bids: [Order], asks: [Order]) {
        for ask in asks { self.asks?.update(price: ask.price, qty: ask.qty) }
        for bid in bids { self.bids?.update(price: bid.price, qty: bid.qty) }
        
        lastBestBid = self.bids?.bestPrice()
        lastBestAsk = self.asks?.bestPrice()
        
        #if DEBUG
        if lastBestBid == nil || lastBestAsk == nil {
            print("⚠️ Критическая ошибка: bid: \(lastBestBid), ask: \(lastBestBid)")
        }
        if let bestBid = lastBestBid, let bestAsk = lastBestAsk, bestBid >= bestAsk {
            print("⚠️ Критическая ошибка: стакан пересекся! Bid: \(bestBid), Ask: \(bestAsk)")
        }
        #endif
    }
    
    func snapshotQty(
        bids bidPrices: [Int64],
        asks askPrices: [Int64]
    ) -> ([Int64], [Int64]) {
        let bidQtys = bidPrices.compactMap {
            bids?.qty(at: $0)
        }
        
        let askQtys = askPrices.compactMap {
            asks?.qty(at: $0)
        }
        
        return (bidQtys, askQtys)
    }
    
    @inline(__always)
    public func bid(at index: Int) -> Level {
        bids?.level(at: index) ?? Level(qty: 0)
    }
    
    @inline(__always)
    public func ask(at index: Int) -> Level {
        asks?.level(at: index) ?? Level(qty: 0)
    }
    
    public func clear() {
        bids?.clear()
        asks?.clear()
    }
}

extension OrderBook {
    
    func imbalance(levels: Int = 10) async -> Double {
        guard
            let bids,
            let asks
        else {
            return 0
        }
        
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
            let bestAskPrice = bestAsk,
            let bids = bids,
            let asks = asks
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

extension OrderBook {
    
    func weightedBookVolume(levels: Int) async -> (bid: Double, ask: Double) {

        var bid = 0.0
        var ask = 0.0

        for i in 0..<levels {

            let weight = 1.0 / Double(i + 1)

            bid += Double(self.bid(at: i).qty) * weight
            ask += Double(self.ask(at: i).qty) * weight
        }

        return (bid, ask)
    }
}
