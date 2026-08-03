//
//  HardStopRule.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 27.07.2026.
//

final class HardStopRule: TradeStrategyRule {
    
    let id = "hard_stop_loss"
    private let closeBlock: (Position, Double, Int64) async -> Position?

    init(closeBlock: @escaping (Position, Double, Int64) async -> Position?) {
        self.closeBlock = closeBlock
    }

    func evaluate(context: MarketContext) async -> StrategyDecision {
        guard
            let position = context.position,
            shouldStop(position, price: context.currentPrice)
        else {
            return .hold
        }
        
        return .action(.close) {
            return await self.closeBlock(position, context.currentPrice, context.timestamp)
        }
    }
    
    private func shouldStop(_ position: Position, price: Double) -> Bool {
        switch position.side {
        case .long: return price <= position.stopPrice
        case .short: return price >= position.stopPrice
        }
    }
}
