//
//  InitialEntryRule.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 27.07.2026.
//

final class InitialEntryRule: TradeStrategyRule {
    
    let id = "initial_entry"
    private let scoreThreshold: Double
    private let cooldownPeriod: Int64
    private let openBlock: (Position.Side, Double, Int64) async -> Void

    init(
        scoreThreshold: Double = 0.8,
        cooldownPeriod: Int64 = 3000,
        openBlock: @escaping (Position.Side, Double, Int64) async -> Void
    ) {
        self.scoreThreshold = scoreThreshold
        self.cooldownPeriod = cooldownPeriod
        self.openBlock = openBlock
    }

    func evaluate(context: MarketContext) async -> StrategyDecision {
        guard
            context.position == nil,
            context.timestamp - context.lastTradeTimeStamp > cooldownPeriod
        else {
            return .hold
        }
        
        if context.signal.score > scoreThreshold && context.ask > .zero {
            return .action(.openLong) {
                await self.openBlock(.long, context.ask, context.timestamp)
            }
        }
        
        if context.signal.score < -scoreThreshold && context.bid > .zero {
            return .action(.openShort) {
                await self.openBlock(.short, context.bid, context.timestamp)
            }
        }
        
        return .hold
    }
}
