//
//  PositionManager.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 04.07.2026.
//

import Foundation

enum TradeAction: Sendable {
    
    case hold
    case openLong
    case openShort
    case close
    case reverseToLong
    case reverseToShort
}

final actor PositionManager {
    
    enum CloseType: String {
        case stop, take, reverse
    }
    
    private(set) var position: Position?
    private let riskManager: RiskManager
    private let scale: Scale
    private let symbol: String
    private let stop: Double
    private let order = OrderBackend()
    private var isProcessing = false
    private var lastTradeTimeStamp: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    
    init(
        symbol: String,
        stop: Double = 50,
        scale: Scale
    ) async throws {
        self.symbol = symbol
        self.riskManager = try await RiskManager(symbol: symbol)
        self.stop = stop / Double(scale.priceScale)
        self.scale = scale
    }
    
    func update(
        signal: SignalResult,
        timestamp: Int64,
        bestBid: Int64?,
        bestAsk: Int64?
    ) async -> TradeAction {
        guard
            !isProcessing,
            timestamp - lastTradeTimeStamp > 3_000
        else {
            return .hold
        }
        
        let bestBid = Double(bestBid ?? 0) / Double(scale.priceScale)
        let bestAsk = Double(bestAsk ?? 0) / Double(scale.priceScale)
        if let position {
            let currentPrice: Double = {
                switch position.side {
                case .long: return bestBid
                case .short: return bestAsk
                }
            }()
            
            guard currentPrice > .zero else { return .hold }
            if shouldStop(position, price: currentPrice) {
                await close(position, closeType: .stop, currentPrice: currentPrice, timestamp: timestamp)
                lastTradeTimeStamp = timestamp
                return .close
            }
            if shouldMomentumDown(signal.details, position: position, price: currentPrice),
                await currentPnlPercentage(position, price: currentPrice) >= 0.006 {
                await updateStopToBreakeven(position, price: currentPrice)
                return .hold
//                await close(position, takeStop: .takeProfit, currentPrice: currentPrice)
//                return .close
            }
            await updateTrailing(position, price: currentPrice)
            if canAdd(position, signal: signal, timestamp: timestamp) {
                let updatedPosition = await addVolume(position, price: currentPrice, timestamp: timestamp)
                self.position = updatedPosition
            }
            
//            switch position.side {
//            case .long:
//                let (_, pnl) = await riskManager.unreleasedPnl(position, price: currentPrice)
//                if signal.score < -0.8 && signal.confidence > 0.8, pnl > 0 {
//                    print("""
//                                    reverseToShort
//                          """
//                    )
//                    await close(position, closeType: .reverse, currentPrice: currentPrice, timestamp: timestamp)
//                    await open(side: .short, price: bestAsk, timestamp: timestamp)
//                    return .reverseToShort
//                }
//            case .short:
//                let (_, pnl) = await riskManager.unreleasedPnl(position, price: currentPrice)
//                if signal.score > 0.8 && signal.confidence > 0.8, pnl > 0 {
//                    print("""
//                                    reverseToLong
//                          """
//                    )
//                    await close(position, closeType: .reverse, currentPrice: currentPrice, timestamp: timestamp)
//                    await open(side: .long, price: bestAsk, timestamp: timestamp)
//                    return .reverseToLong
//                }
//            }
            return .hold
        } else {
            if signal.score > 0.8 /*&& signal.confidence > 0.5*/ && bestAsk > .zero {
                await open(side: .long, price: bestAsk, timestamp: timestamp)
                return .openLong
            }
            
            if signal.score < -0.8 /*&& signal.confidence > 0.5*/ && bestBid > .zero {
                await open(side: .short, price: bestBid, timestamp: timestamp)
                return .openShort
            }
        }
        return .hold
    }
    
    func update(_ position: Position) async {
        if position.qty > 0 {
            let stop = position.side == .long ? position.entryPrice - self.stop : position.entryPrice + self.stop
            self.position = position
            self.position?.stopPrice = stop
            
            print("""
                    >: open \(position.side): price: \(formatted(position.entryPrice)), stop: \(formatted(stop)), qty: \(formatted(position.qty))
                  """
            )
        } else {
            await riskManager.apply(pnl: position.unrealisedPnl)
            let balance = await riskManager.accountBalance
            print("""
                            close balance: \(formatted(balance)), pnl: \(String(format: "%+.2f", position.unrealisedPnl))
                  
                  """
            )
            self.position = nil
        }
        isProcessing = false
    }
    
    private func shouldMomentumDown(_ details: SignalDetails, position: Position, price: Double) -> Bool {
        let ofi = abs(Double(details.ofi1))
        let delta = abs(Double(details.delta1))
        let acceleration = (details.ofiAcceleration + details.deltaAcceleration) * 0.05
        let confirmation = details.ofiConfirmation * details.deltaConfirmation
        let imbalance = abs(Double(details.imbalance))
        
        let momentum = ofi * 0.35 + delta * 0.35 + acceleration * 0.15 + confirmation * 0.10 + imbalance * 0.05
        let fading = details.ofi1 < details.ofi3 * 0.5
        let volumeDrying = details.delta1 < details.delta3 * 0.5
        
        return fading &&
               volumeDrying &&
               momentum < 0.15
    }
    
    private func currentPnlPercentage(_ position: Position, price: Double) async -> Double {
        let balance = await riskManager.accountBalance
        let (_, pnl) = await riskManager.unreleasedPnl(position, price: price)
        return pnl / balance
    }
    
    private func close(_ position: Position, closeType: CloseType, currentPrice: Double, timestamp: Int64) async {
//        do {
//            try await order.create(
//                order: CreateOrder(
//                    symbol: symbol,
//                    side: position.side == .long ? .sell : .buy,
//                    qty: String(format: "%.3f", position.qty),
//                    reduceOnly: true
//                )
//            )
//            isProcessing = true
//        } catch {
//            print(">: \(error)")
//        }
        let (diff, pnl) = await riskManager.unreleasedPnl(position, price: currentPrice)
        await riskManager.apply(pnl: pnl)
        let balance = await riskManager.accountBalance
        print(
          """
                    close by \(closeType.rawValue), at price \(formatted(currentPrice)), diff: \(formatted(diff)),
                          balance: \(pnl > 0 ? "🟢" : "🔴"), \(formatted(balance)), pnl: \(String(format: "%+.2f", pnl)), date: \(Date(timeIntervalSince1970: Double(timestamp) / 1000.0))
          
          """
        )
        self.position = nil
    }
    
    private func open(side: Position.Side, price: Double, timestamp: Int64) async {
//        do {
//            let stop = side == .long ? price - stop : price + stop
//            let qty = await riskManager.positionSize(entry: price, stop: stop)
//            try await order.create(
//                order: CreateOrder(
//                    symbol: symbol,
//                    side: side == .long ? .buy : .sell,
//                    qty: String(format: "%.3f", qty),
//                    reduceOnly: nil
//                )
//            )
//            isProcessing = true
//        } catch {
//            print(">: \(error)")
//        }
      
        let stop = side == .long ? price - self.stop : price + self.stop
        let qty = await riskManager.positionSize(entry: price, stop: stop)
        let position = Position(
            symbol: symbol,
            side: side,
            firstEntryPrice: price,
            entryPrice: price,
            bestPrice: price,
            qty: qty,
            stopPrice: stop
        )
        let (_, pnl) = await riskManager.unreleasedPnl(position, price: price)
        print("""
                >: open \(side): price: \(price), stop: \(stop), qty: \(qty), unreleasedPnl: \(String(format: "%+.2f", pnl)), date: \(Date(timeIntervalSince1970: Double(timestamp) / 1000.0))
              """
        )
        self.position = position
    }
    
    private func updateStopToBreakeven(
        _ position: Position,
        price: Double,
        minMove: Double = 10
    ) async {
        var current = position
        
        // Проверка 1: Стоп уже находится в безубытке (или лучше)
        if (current.side == .long && current.stopPrice >= current.entryPrice + minMove / Double(scale.priceScale)) ||
           (current.side == .short && current.stopPrice <= current.entryPrice - minMove / Double(scale.priceScale)) {
            return
        }
        
//        // Проверка 2: Ушла ли цена достаточно далеко в плюс
//        guard
//            current.side == .long ? (price >= current.entryPrice + minMove)
//                                  : (price <= current.entryPrice - minMove)
//        else {
//            return
//        }
        
        // Вычисляем новый уровень стопа с учетом знака направления
        let newStop = current.entryPrice + (minMove * current.side.sign)
        let (diff, pnl) = await riskManager.unreleasedPnl(position, price: newStop)
        
        print("""
                        breakeven (\(formatted(diff))): stop: \(formatted(current.stopPrice)) -> \(formatted(newStop)), unrealised pnl: \(String(format: "%+.2f", pnl))
              """
        )
        // Обновляем состояние позиции
        current.bestPrice = price
        current.stopPrice = newStop
        self.position = current
    }
    
    private func updateTrailing(
        _ position: Position,
        price: Double,
        trailing: Double = 50
    ) async {
        var current = position
        
        // 1. Проверяем состояние безубытка
        let isAtBreakeven = current.side == .long ? (current.stopPrice >= current.entryPrice)
                                                  : (current.stopPrice <= current.entryPrice)
        
        // 2. Если стоп уже в БУ, включаем короткий трейлинг 50, иначе стандартный 100
        let actualTrailing: Double = {
            switch current.additions {
            case 0: return isAtBreakeven ? (25.0) / Double(scale.priceScale) : trailing / Double(scale.priceScale)
            case 1: return 20.0 / Double(scale.priceScale)
            case 2: return 15.0 / Double(scale.priceScale)
            case 3: return 10.0 / Double(scale.priceScale)
            default: return 5.0 / Double(scale.priceScale)
            }
        }()
        
        // 3. Чувствительность обновления экстремума (после БУ или добавлений реагируем быстрее)
        let isAggressive = isAtBreakeven || current.additions > 0
        let currentMinMove: Double = isAggressive ? (2.0) / Double(scale.priceScale) : (10.0) / Double(scale.priceScale)
        
        // Проверяем, обновила ли цена экстремум
        let isBestPriceUpdated = current.side == .long ? (price > current.bestPrice + currentMinMove)
                                                       : (price < current.bestPrice - currentMinMove)
        
        guard isBestPriceUpdated else { return }
        
        // 4. Вычисляем потенциальный новый стоп
        let calculatedStop = price - (actualTrailing * current.side.sign)
        
        // Для лонга стоп может только расти (max), для шорта — только падать (min)
        let newStop = current.side == .long ? max(current.stopPrice, calculatedStop)
                                            : min(current.stopPrice, calculatedStop)
        
        // Если математически стоп не улучшился, выходим до обновления
        guard (current.side == .long && newStop > current.stopPrice) ||
              (current.side == .short && newStop < current.stopPrice) else { return }
        
        // 5. Проводим расчеты и пишем лог только при реальном изменении ордера
        let (_, pnl) = await riskManager.unreleasedPnl(position, price: newStop)
        
        print("""
                        trailing (\(actualTrailing)): stop: \(formatted(current.stopPrice)) -> \(formatted(newStop)), unrealised pnl: \(String(format: "%+.2f", pnl))
              """
        )
        
        current.bestPrice = price
        current.stopPrice = newStop
        self.position = current
    }
    
    private func shouldStop(_ position: Position, price: Double) -> Bool {
        switch position.side {
        case .long: return price <= position.stopPrice
        case .short: return price >= position.stopPrice
        }
    }
    
    /// Метод проверяет:
    /// - что было менее трех добавлений объема на позицию,
    /// - что прошло менее трех секунд с момента последнего добавления объема
    /// - что есть сигнал в направлении открытой позиции
    ///
    private func canAdd(
        _ position: Position,
        signal: SignalResult,
        timestamp: Int64
    ) -> Bool {
        guard
            position.additions < 3,
            timestamp - position.lastAdditionAt > 5_000
        else {
            return false
        }
        
        let referencePrice = position.lastAdditionPrice ?? position.firstEntryPrice
        
        switch position.side {
        case .long:
            return position.stopPrice >= position.entryPrice &&
                   position.bestPrice >= referencePrice + stop &&
                   signal.score > 0.9 &&
                   signal.confidence > 0.5
        case .short:
            return position.stopPrice <= position.entryPrice &&
                   position.bestPrice <= referencePrice - stop &&
                   signal.score < -0.9 &&
                   signal.confidence > 0.5
        }
    }
    
    /// Метод добавляет:
    /// - двойной объем к действующей позиции и меняет цену (entryPrice) на средневзвешанную
    ///
    private func addVolume(
        _ position: Position,
        price: Double,
        timestamp: Int64
    ) async -> Position {
        var position = position
        let positionQty = await riskManager.positionSize(entry: price, stop: position.stopPrice)
        
        let multiplier: Double = {
            switch position.additions {
            case 0: return 0.5
            case 1: return 0.25
            case 2: return 0.125
            default : return 0.0
            }
        }()
        
        let newQty = positionQty * multiplier
        
        guard newQty > 0 else { return position }
        let totalQty = position.qty + newQty
        let avgPrice = (position.entryPrice * position.qty +
                        price * newQty) / totalQty
        
        switch position.side {
        case .long:
            let minStop = avgPrice + (position.stopPrice - position.entryPrice) * (position.qty / totalQty)
            position.stopPrice = max(position.stopPrice, minStop)
            
        case .short:
            let maxStop = avgPrice - (position.entryPrice - position.stopPrice) * (position.qty / totalQty)
            position.stopPrice = min(position.stopPrice, maxStop)
        }
        
        position.entryPrice = avgPrice
        position.qty = totalQty
        position.additions += 1
        position.lastAdditionAt = timestamp
        position.lastAdditionPrice = price
        
        let (_, pnl) = await riskManager.unreleasedPnl(position, price: price)
        
        print("""
                        add qty \(position.additions): \(String(format: "%.3f", newQty)) -> \(String(format: "%.3f", totalQty)), entryPrice: \(formatted(avgPrice)), current pnl: \(String(format: "%+.2f", pnl))
              """
        )
        return position
    }
    
//    private func calculatePnl(_ position: Position, price: Double) -> (Double, Double) {
//        let diff = position.side == .long
//                ? price - position.entryPrice
//                : position.entryPrice - price
//
//        let pnl = (diff * position.qty) - 3.1
//
//        return (diff, pnl)
//    }
    
    private func formatted(_ value: Double) -> String {
        return String(format: "%.2f", value)
    }
}
