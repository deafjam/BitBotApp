//
//  DepthSynchronizer.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 14.06.2026.
//

import Foundation

struct DepthEvent {
    
    let isSnapshot: Bool
    let updateId: Int64
    let sequence: Int64
    
    let bids: [Order]
    let asks: [Order]
}

final actor DepthSynchronizer {
    
    private var isSnapshotLoaded: Bool = false
    private var lastSequence: Int64 = 0
    public let orderBook: OrderBook
    private var isResyncing = false
    
    init(symbolLastPrice: Int64) {
        self.orderBook = OrderBook(
            basePrice: symbolLastPrice,
            tickSize: 1,
            depth: 100000
        )
    }
    
    func onWebSocketEvent(_ event: DepthEvent) async {
        guard !isResyncing else { return }
        if event.isSnapshot {
            await applySnapshot(event)
        }
        
        guard isSnapshotLoaded else { return }
        
        await applyLive(event)
    }
    
    private func applySnapshot(_ event: DepthEvent) async {
        await orderBook.clear()
        await orderBook.applyUpdate(bids: event.bids, asks: event.asks)
        self.lastSequence = event.sequence
        isSnapshotLoaded = true
    }
    
    private func applyLive(_ event: DepthEvent) async {
        guard event.sequence > lastSequence else { return }
        await orderBook.applyUpdate(bids: event.bids, asks: event.asks)
        self.lastSequence = event.sequence
    }
    
    public func forceReset() async {
        isResyncing = true
        isSnapshotLoaded = false
        lastSequence = 0
        await orderBook.clear()
        isResyncing = false
    }
}
