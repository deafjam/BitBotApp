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
    private let atrMultiplier: Double
    private let openBlock: (Position.Side, Double, Double, Int64) async -> Position?

    init(
        scoreThreshold: Double = 0.8,
        cooldownPeriod: Int64 = 3000,
        atrMultiplier: Double = 2.0,
        openBlock: @escaping (Position.Side, Double, Double, Int64) async -> Position?
    ) {
        self.scoreThreshold = scoreThreshold
        self.cooldownPeriod = cooldownPeriod
        self.atrMultiplier = atrMultiplier
        self.openBlock = openBlock
    }

    func evaluate(context: MarketContext) async -> StrategyDecision {
        guard
            context.position == nil,
            context.timestamp - context.lastTradeTimeStamp > cooldownPeriod,
            let currentATR = context.signal.details.currentATR
        else {
            return .hold
        }
        
        let stopDistance = currentATR * atrMultiplier
        
        if context.signal.score > scoreThreshold && context.ask > .zero {
            let dynamicStop = context.ask - stopDistance
            return .action(.hold) {
                return await self.openBlock(.long, context.ask, dynamicStop, context.timestamp)
            }
        }
        
        if context.signal.score < -scoreThreshold && context.bid > .zero {
            let dynamicStop = context.bid + stopDistance
            return .action(.hold) {
                return await self.openBlock(.short, context.bid, dynamicStop, context.timestamp)
            }
        }
        
        return .hold
    }
}
