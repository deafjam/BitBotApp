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
    
    private let tickSize: Int64 = 1
    private let maxDepth: Int64 = 100000
    
    init() {
        self.orderBook = OrderBook()
    }
    
    func onWebSocketEvent(_ event: DepthEvent) async {
        guard !isResyncing else { return }
        if event.isSnapshot {
            await applySnapshot(event)
            return
        }
        guard isSnapshotLoaded else { return }
        await applyLive(event)
    }
    
    private func applySnapshot(_ event: DepthEvent) async {
        await orderBook.clear()
        await orderBook.applySnapshot(bids: event.bids, asks: event.asks, tickSize: tickSize, depth: maxDepth)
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
