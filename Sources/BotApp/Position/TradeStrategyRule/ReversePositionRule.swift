//
//  ReversePositionRule.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 27.07.2026.
//

final class ReversePositionRule: TradeStrategyRule {
    
    let id = "reverse_position"
    private let riskManager: RiskManager
    private let scoreThreshold: Double
    private let atrMultiplier: Double
    
    private let closeBlock: (Position, Double, Int64) async -> Void
    private let openBlock: (Position.Side, Double, Double, Int64) async -> Void

    init(
        riskManager: RiskManager,
        scoreThreshold: Double = 0.8,
        atrMultiplier: Double = 2.0,
        closeBlock: @escaping (Position, Double, Int64) async -> Void,
        openBlock: @escaping (Position.Side, Double, Double, Int64) async -> Void
    ) {
        self.riskManager = riskManager
        self.scoreThreshold = scoreThreshold
        self.atrMultiplier = atrMultiplier
        self.closeBlock = closeBlock
        self.openBlock = openBlock
    }

    func evaluate(context: MarketContext) async -> StrategyDecision {
        guard
            let position = context.position,
            let currentATR = context.currentATR
        else {
            return .hold
        }
        let (_, pnl) = await riskManager.unreleasedPnl(position, price: context.currentPrice)
        
        // Переворот разрешен только если текущая позиция в плюсе
        guard pnl > 0 else { return .hold }
        
        let stopDistance = currentATR * atrMultiplier
        
        switch position.side {
        case .long:
            if context.signal.score < -scoreThreshold {
                let dynamicStop = context.bid + stopDistance
                return .action(.reverseToShort) {
                    await self.closeBlock(position, context.currentPrice, context.timestamp)
                    await self.openBlock(.short, context.ask, dynamicStop, context.timestamp)
                    print("""
                                    reverseToShort
                          """
                    )
                }
            }
        case .short:
            if context.signal.score > scoreThreshold {
                let dynamicStop = context.bid - stopDistance
                return .action(.reverseToLong) {
                    await self.closeBlock(position, context.currentPrice, context.timestamp)
                    await self.openBlock(.long, context.ask, dynamicStop, context.timestamp)
                    print("""
                                    reverseToLong
                          """
                    )
                }
            }
        }
        return .hold
    }
}
