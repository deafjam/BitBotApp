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
    
    var isOrderRelated: Bool {
        switch self {
        case .hold: return false
        default: return true
        }
    }
}

actor PositionManager {
    
    enum CloseType: String {
        case stop, take, reverse
    }
    
    private var position: Position?
    private let riskManager: RiskManager
    private let scale: Scale
    private let symbol: String
    private let stop: Double
    private let order = OrderBackend()
    private var isProcessing = false
    private var lastTradeTimeStamp: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    private var pipeline: [TradeStrategyRule] = []
    
    private static let logDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd-MM-yyyy HH:mm:ss"
        return formatter
    }()
    
    init(
        symbol: String,
        stop: Double = 10,
        scale: Scale
    ) async throws {
        self.symbol = symbol
        self.riskManager = try await RiskManager(symbol: symbol)
        self.stop = stop / Double(scale.priceScale)
        self.scale = scale
        setupPipeline()
    }
    
    func setupPipeline() {
        self.pipeline = [
            HardStopRule(
                closeBlock: { [weak self] in await self?.close($0, closeType: .stop, currentPrice: $1, timestamp: $2) }
            ),
            BreakevenRule(
                riskManager: self.riskManager,
                updateBlock: { [weak self] in await self?.updateStopToBreakeven($0, price: $1) }
            ),
            TrailingStopRule(
                riskManager: self.riskManager,
                updateTrailingBlock: { [weak self] position, oldStop, newStop, pts in
                    guard let self else { return }
                    await updatePositionState(position)
                    let (_, pnl) = await riskManager.unreleasedPnl(position, price: newStop)
                    
                    print("""
                                    trailing (\(await formattedPrice(pts))): stop: \(await formattedPrice(oldStop)) -> \(await formattedPrice(newStop)), unrealised pnl: \(String(format: "%+.2f", pnl))
                          """
                    )
                }
            ),
            AddVolumeRule(
                stop: self.stop,
                addVolumeBlock: { [weak self] in await self?.addVolume($0, price: $1, timestamp: $2) ?? $0 },
                positionUpdater: { [weak self] position in await self?.updatePositionState(position) }
            ),
            ReversePositionRule(
                riskManager: self.riskManager,
                closeBlock: { [weak self] in await self?.close($0, closeType: .reverse, currentPrice: $1, timestamp: $2) },
                openBlock: { [weak self] in await self?.open(side: $0, price: $1, timestamp: $2) }
            ),
            InitialEntryRule(
                openBlock: { [weak self] in await self?.open(side: $0, price: $1, timestamp: $2) }
            )
        ]
    }
    
    private func updatePositionState(_ updatedPosition: Position) {
        self.position = updatedPosition
    }
    
    func update(
        signal: SignalResult,
        timestamp: Int64,
        bestBid: Int64?,
        bestAsk: Int64?
    ) async -> TradeAction {
        let bestBid = Double(bestBid ?? 0) / Double(scale.priceScale)
        let bestAsk = Double(bestAsk ?? 0) / Double(scale.priceScale)
        guard bestBid > 0, bestAsk > 0 else { return .hold }
        
        let context = MarketContext(
            signal: signal,
            timestamp: timestamp,
            bid: bestBid,
            ask: bestAsk,
            position: self.position,
            lastTradeTimeStamp: self.lastTradeTimeStamp
        )
        
        if let hardStop = pipeline.first(where: { $0 is HardStopRule }) {
            let decision = await hardStop.evaluate(context: context)
            if case .action(let action, let execution) = decision {
                await execution()
                lastTradeTimeStamp = timestamp
                return action
            }
        }
        
        guard !isProcessing else { return .hold }

        var finalAction: TradeAction = .hold
        
        for rule in pipeline where !(rule is HardStopRule) {
            let decision = await rule.evaluate(context: context)
            
            if case .action(let action, let execution) = decision {
                if action.isOrderRelated {
                    self.isProcessing = true
                }
                await execution()
                finalAction = action
                
                if action != .hold {
                    break
                }
            }
        }
        
        return finalAction
    }
    
    func update(_ position: Position) async {
//        if position.qty > 0 {
//            let stop = position.side == .long ? position.entryPrice - self.stop : position.entryPrice + self.stop
//            self.position = position
//            self.position?.stopPrice = stop
//            
//            print("""
//                    >: open \(position.side): price: \(formattedPrice(position.entryPrice)), stop: \(formattedPrice(stop)), qty: \(formattedQty(position.qty))
//                  """
//            )
//        } else {
//            await riskManager.apply(pnl: position.unrealisedPnl)
//            let balance = await riskManager.accountBalance
//            print("""
//                            close balance: \(formatted(balance)), pnl: \(String(format: "%+.2f", position.unrealisedPnl))
//                  
//                  """
//            )
//            self.position = nil
//        }
//        isProcessing = false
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
                    close by \(closeType.rawValue), at price \(formattedPrice(currentPrice)), diff: \(formattedPrice(diff)),
                          balance: \(pnl > 0 ? "🟢" : "🔴"), \(formatted(balance)), pnl: \(String(format: "%+.2f", pnl)), date: \(formattedDate(timestamp))
          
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
        let stopPercent = 0.0025
        let stopDistance = price * stopPercent
        
        let stop = side == .long ? price - stopDistance : price + stopDistance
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
                >: open \(side): price: \(formattedPrice(price)), stop: \(formattedPrice(stop)), qty: \(formattedQty(qty)), unreleasedPnl: \(String(format: "%+.2f", pnl)), date: \(formattedDate(timestamp))
              """
        )
        self.position = position
    }
    
    private func updateStopToBreakeven(
        _ position: Position,
        price: Double
    ) async {
        var current = position
        let initialStopDistance = abs(current.entryPrice - current.stopPrice)
        let triggerDistance = initialStopDistance * 1.2
        if (current.side == .long && current.stopPrice >= current.entryPrice) ||
            (current.side == .short && current.stopPrice <= current.entryPrice) {
            return
        }
        let currentMove = current.side == .long ? price - current.entryPrice : current.entryPrice - price
        guard currentMove >= triggerDistance else { return }
        let safetyPlus = initialStopDistance * 0.05
        let newStop = current.entryPrice + (safetyPlus * Double(current.side.sign))
        let (diff, pnl) = await riskManager.unreleasedPnl(position, price: newStop)
        
        print("""
                        breakeven (\(formatted(diff))): stop: \(formattedPrice(current.stopPrice)) -> \(formattedPrice(newStop)), unrealised pnl: \(String(format: "%+.2f", pnl))
              """
        )
        // Обновляем состояние позиции
        current.bestPrice = price
        current.stopPrice = newStop
        self.position = current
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
                        add qty \(position.additions): \(formattedQty(newQty)) -> \(formattedQty(totalQty)), entryPrice: \(formattedPrice(avgPrice)), current pnl: \(String(format: "%+.2f", pnl))
              """
        )
        return position
    }
}

extension PositionManager {
    
    private func formatted(_ value: Double) -> String {
        return String(format: "%.2f", value)
    }
    
    private func formattedPrice(_ value: Double) -> String {
        let fractionDigits = Int(log10(Double(scale.priceScale)))
        return String(format: "%.*f", fractionDigits, value)
    }
    
    private func formattedQty(_ value: Double) -> String {
        let fractionDigits = Int(log10(Double(scale.qtyScale)))
        return String(format: "%.*f", fractionDigits, value)
    }
    
    private func formattedDate(_ timestamp: Int64) -> String {
        let dateFromTimestamp = Date(timeIntervalSince1970: Double(timestamp) / 1000.0)
        return Self.logDateFormatter.string(from: dateFromTimestamp)
    }
}
