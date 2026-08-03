//
//  AddVolumeRule.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 27.07.2026.
//

//final class AddVolumeRule: TradeStrategyRule {
//    
//    let id = "add_volume"
//    private let stop: Double
//    private let addVolumeBlock: (Position, Double, Int64) async -> Position
//    private let positionUpdater: (Position) async -> Void
//
//    init(
//        stop: Double,
//        addVolumeBlock: @escaping (Position, Double, Int64) async -> Position,
//        positionUpdater: @escaping (Position) async -> Void
//    ) {
//        self.stop = stop
//        self.addVolumeBlock = addVolumeBlock
//        self.positionUpdater = positionUpdater
//    }
//
//    func evaluate(context: MarketContext) async -> StrategyDecision {
//        guard
//            let position = context.position,
//            canAdd(position, signal: context.signal, timestamp: context.timestamp)
//        else {
//            return .hold
//        }
//        
//        return .action(.hold) { // Изменяет позицию, но не прерывает логику реверса ниже
//            let updatedPosition = await self.addVolumeBlock(position, context.currentPrice, context.timestamp)
//            await self.positionUpdater(updatedPosition)
//        }
//    }
//    
//    private func canAdd(_ position: Position, signal: SignalResult, timestamp: Int64) -> Bool {
//        guard
//            position.additions < 3,
//            timestamp - position.lastAdditionAt > 5_000
//        else {
//            return false
//        }
//        
//        let referencePrice = position.lastAdditionPrice ?? position.firstEntryPrice
//        
//        switch position.side {
//        case .long:
//            return position.stopPrice >= position.entryPrice &&
//            position.bestPrice >= referencePrice + stop &&
//            signal.score > 0.9
//        case .short:
//            return position.stopPrice <= position.entryPrice &&
//            position.bestPrice <= referencePrice - stop &&
//            signal.score < -0.9
//        }
//    }
//}
