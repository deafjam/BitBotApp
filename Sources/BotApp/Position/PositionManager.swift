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
        case stop, take, reverse, half
    }
    
    private let riskManager: RiskManager
    private let scale: Scale
    private let symbol: String
    private let coordinator: StrategyCoordinator
    private let positionStore: PositionStore
    private let order = OrderBackend()
    private var isProcessing = false
    private var lastTradeTimeStamp: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    
    private static let logDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd-MM-yyyy HH:mm:ss"
        return formatter
    }()
    
    init(
        symbol: String,
        scale: Scale
    ) async throws {
        self.symbol = symbol
        self.riskManager = try await RiskManager(symbol: symbol)
        self.positionStore = PositionStore()
        self.coordinator = StrategyCoordinator(positionStore: positionStore)
        self.scale = scale
        await setupRules()
    }
     
    func setupRules() async {
        let rules: [TradeStrategyRule] = [
            HardStopRule(
                closeBlock: { [weak self] position, price, timestamp in
                    await self?.update(timestamp)
                    await self?.close(position, closeType: .stop, currentPrice: price, timestamp: timestamp)
                    return nil
                }
            ),
            InitialEntryRule(
                openBlock: { [weak self] side, price, stop, timestamp in
                    return await self?.open(side: side, price: price, stop: stop, timestamp: timestamp)
                }
            ),
            BreakevenRule(
                riskManager: self.riskManager,
                updateBlock: { [weak self] position, price, oldStop, newStop in
                    await self?.updateStopToBreakeven(position, price: price, oldStop: oldStop, newStop: newStop)
                    return position
                }
            ),
            ReversePositionRule(
                riskManager: self.riskManager,
                reverseBlock: { [weak self] oldPosition, newSide, entryPrice, stopPrice, timestamp in
                    await self?.close(oldPosition, closeType: .half, currentPrice: entryPrice, timestamp: timestamp)
                    print("""
                                    reverseTo\(newSide.rawValue.uppercased())
                          """
                    )
                    return await self?.open(side: newSide, price: entryPrice, stop: stopPrice, timestamp: timestamp)
                }
            ),
            TakeProfitRule(
                closeBlock: { [weak self] position, price, timestamp in
                    await self?.close(position, closeType: .half, currentPrice: price, timestamp: timestamp)
                    return position
                }
            ),
            TrailingStopRule(
                updateTrailingBlock: { [weak self] position, oldStop, newStop, trailingDistance in
                    await self?.trailing(position, oldStop: oldStop, newStop: newStop, trailingDistance: trailingDistance)
                    return position
                }
            ),
//            AddVolumeRule(
//                stop: self.stop,
//                addVolumeBlock: { [weak self] in await self?.addVolume($0, price: $1, timestamp: $2) ?? $0 },
//                positionUpdater: { [weak self] position in await self?.updatePositionState(position) }
//            ),
        ]
        await coordinator.setupRules(rules)
    }
    
    private var localLastTradeTimestamp: Int64 = 0
    
    func update(
        signal: SignalResult,
        timestamp: Int64,
        bestBid: Int64?,
        bestAsk: Int64?
    ) async {
        guard let bestBid, let bestAsk else { return }
        
        let bid = Double(bestBid) / Double(scale.priceScale)
        let ask = Double(bestAsk) / Double(scale.priceScale)
        
        let position = await positionStore.getPosition()
        
        let context = MarketContext(
            signal: signal,
            timestamp: timestamp,
            bid: bid,
            ask: ask,
            position: position,
            lastTradeTimeStamp: self.lastTradeTimeStamp
        )
        
        await coordinator.process(initialContext: context)
    }
    
    func update(_ lastTradeTimeStamp: Int64) {
        self.lastTradeTimeStamp = lastTradeTimeStamp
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
//        var newPosition = position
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
//        self.position = nil
    }
    
    private func trailing(_ position: Position, oldStop: Double, newStop: Double, trailingDistance: Double) async {
        let (_, pnl) = await riskManager.unreleasedPnl(position, price: newStop)
        
        print("""
                        trailing (\(formattedPrice(trailingDistance))): stop: \(formattedPrice(oldStop)) -> \(formattedPrice(newStop)), unrealised pnl: \(String(format: "%+.2f", pnl))
              """
        )
    }
    
    private func open(side: Position.Side, price: Double, stop: Double, timestamp: Int64) async -> Position {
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

        let qty = await riskManager.positionSize(entry: price, stop: stop)
        let position = Position(
            symbol: symbol,
            side: side,
            firstEntryPrice: price,
            entryPrice: price,
            bestPrice: price,
            qty: qty,
            stopPrice: stop,
            isTakeProfitTriggered: false
        )
        let (_, pnl) = await riskManager.unreleasedPnl(position, price: price)
        print("""
                >: open \(side): price: \(formattedPrice(price)), stop: \(formattedPrice(stop)):(\(String(format: "%.2f", abs(price - stop)))), qty: \(formattedQty(qty)), unreleasedPnl: \(String(format: "%+.2f", pnl)), date: \(formattedDate(timestamp))
              """
        )
        return position
    }
    
    private func updateStopToBreakeven(
        _ position: Position,
        price: Double,
        oldStop: Double,
        newStop: Double
    ) async {

        let (diff, pnl) = await riskManager.unreleasedPnl(position, price: newStop)
        
        print("""
                        breakeven (\(formatted(diff))): price: \(formattedPrice(price)), stop: \(formattedPrice(oldStop)) -> \(formattedPrice(newStop)), unrealised pnl: \(String(format: "%+.2f", pnl))
              """
        )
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
