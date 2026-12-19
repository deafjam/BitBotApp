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

actor SpoofingDetector {
    
    private var orders: [Int64: SpoodOrder] = [:]
    private var volumeHistory: [Int64] = []

    private let spoofMultiplier: Double = 1.0
    
    private let minSpoofQtyFloor: Int64 = 100
    private let maxLifetime: Int64 = 300       // ms
    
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
        
        // Множество для фиксации ВСЕХ ключей цен, пришедших в этом тике стакана
        var currentPriceKeys = Set<Int64>()
        
        // 1. Обрабатываем Bid (Бай-стена, спуфит SELL-сайд при снятии)
        for order in bids {
            let key = order.price
            currentPriceKeys.insert(key)
            await processVisibleOrder(
                side: .buy,
                price: order.price,
                qty: order.qty,
                timestamp: eventTime,
                key: key
            )
        }
        
        // 2. Обрабатываем Ask (Селл-стена, спуфит BUY-сайд при снятии)
        for order in asks {
            let key = -order.price // Отрицательный ключ для шортов
            currentPriceKeys.insert(key)
            await processVisibleOrder(
                side: .sell,
                price: order.price,
                qty: order.qty,
                timestamp: eventTime,
                key: key
            )
        }
        
        // 3. [Visual Anchor] Детекция исчезнувших заявок
        // Проверяем наши отслеживаемые ордера. Если цены нет в текущем стакане — её сняли!
        for (key, oldOrder) in orders {
            if !currentPriceKeys.contains(key) {
                // Заявка исчезла (qty стала 0)
                await handleOrderDisappearance(
                    key: key,
                    old: oldOrder,
                    timestamp: eventTime
                )
            }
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
        let factor = exp(-dt / 1000.0) // Затухание за 1 секунду
        buyScore *= factor
        sellScore *= factor
        lasDecayTimestamp = now
    }
    
    private func updateVolumeStats(_ orders: [Order]) {
        for order in orders {
            volumeHistory.append(order.qty)
        }
        if volumeHistory.count > 1000 {
            volumeHistory.removeFirst(volumeHistory.count - 1000)
        }
    }
    
    private func dynamicMinSpoofQty() -> Int64 {
        guard !volumeHistory.isEmpty else { return minSpoofQtyFloor }
        let sorted = volumeHistory.sorted()
        // Берём 90-й или 95-й перцентиль как маркер "крупного объема" напрямую
        let index = Int(Double(sorted.count) * 0.90)
        let percentile = sorted[min(index, sorted.count - 1)]
        return max(minSpoofQtyFloor, Int64(Double(percentile) * spoofMultiplier))
    }
    
    // Обработка ордера, который ЕСТЬ в текущем стакане
    private func processVisibleOrder(
        side: Side,
        price: Int64,
        qty: Int64,
        timestamp: Int64,
        key: Int64
    ) async {
        if var old = orders[key] {
            // Если объем увеличился — обновляем пиковый объем спуфа
            old.qty = max(old.qty, qty)
            orders[key] = old
        } else {
            // Новая заявка. Встает на трекинг, только если она больше динамического порога
            guard qty >= dynamicMinSpoofQty() else { return }
            orders[key] = SpoodOrder(
                timestap: timestamp,
                side: side,
                price: price,
                qty: qty
            )
        }
    }
    
    // Обработка ордера, который ИСЧЕЗ из стакана (снят или исполнен)
    private func handleOrderDisappearance(
        key: Int64,
        old: SpoodOrder,
        timestamp: Int64
    ) async {
        orders.removeValue(forKey: key)
        
        let lifetime = timestamp - old.timestap
        // Если заявка жила слишком долго — это настоящий инвестор, а не спуфер
        guard lifetime <= maxLifetime else { return }
        
        // Вычисляем проторгованный объем по этой цене за время жизни заявки
        // Для лонг-стены (.buy) смотрим рыночные продажи (.sell), которые бьют в биды
        let marketSideToWatch: Side = (old.side == .buy) ? .sell : .buy
        
        let traded = await tradedVolume(
            side: marketSideToWatch,
            price: old.price,
            from: old.timestap,
            to: timestamp
        )
        
        let executionRatio = min(Double(traded) / Double(max(old.qty, 1)), 1.0)
        let removedRatio = 1.0 - executionRatio
        
        // Если заявку сожрали рынком (executionRatio высокий), removedRatio будет около 0.
        // Спуфинг засчитывается только если заявку ИМЕННО СНЯЛИ руками до исполнения.
        guard removedRatio > 0.1 else { return }
        
        let lifetimeRatio = 1.0 - Double(lifetime) / Double(maxLifetime)
        let sizeRatio = min(Double(old.qty) / Double(dynamicMinSpoofQty() * 5), 1.0)
        
        let spoofScore = removedRatio * lifetimeRatio * sizeRatio
        
        // Если убрали крупный BID (.buy) перед носом — это фейковое давление вверх,
        // значит спуфер играет за СЕЛЛ (хочет шортить). Начисляем в sellScore.
        if old.side == .buy {
            sellScore += spoofScore
        } else {
            buyScore += spoofScore
        }
    }
        
    private func tradedVolume(
        side: Side,
        price: Int64,
        from: Int64,
        to: Int64
    ) async -> Int64 {
        var volume: Int64 = 0
        let trades = await tradeBuffer.trades
        // В HFT часто проверяют диапазон цен (price - slippage ... price + slippage),
        // но оставим точное совпадение, как у вас.
        for trade in trades where trade.timestamp >= from && trade.timestamp <= to && trade.side == side && trade.price == price {
            volume += trade.qty
        }
        return volume
    }
}
