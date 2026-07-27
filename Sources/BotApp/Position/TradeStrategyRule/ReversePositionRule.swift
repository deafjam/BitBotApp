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
    
    private let closeBlock: (Position, Double, Int64) async -> Void
    private let openBlock: (Position.Side, Double, Int64) async -> Void

    init(
        riskManager: RiskManager,
        scoreThreshold: Double = 0.8,
        closeBlock: @escaping (Position, Double, Int64) async -> Void,
        openBlock: @escaping (Position.Side, Double, Int64) async -> Void
    ) {
        self.riskManager = riskManager
        self.scoreThreshold = scoreThreshold
        self.closeBlock = closeBlock
        self.openBlock = openBlock
    }

    func evaluate(context: MarketContext) async -> StrategyDecision {
        guard let position = context.position else { return .hold }
        let (_, pnl) = await riskManager.unreleasedPnl(position, price: context.currentPrice)
        
        // Переворот разрешен только если текущая позиция в плюсе
        guard pnl > 0 else { return .hold }
        
        let signal = context.signal
        
        switch position.side {
        case .long:
            if signal.score < -scoreThreshold {
                return .action(.reverseToShort) {
                    await self.closeBlock(position, context.currentPrice, context.timestamp)
                    await self.openBlock(.short, context.ask, context.timestamp)
                    print("""
                                    reverseToShort
                          """
                    )
                }
            }
        case .short:
            if signal.score > scoreThreshold {
                return .action(.reverseToLong) {
                    await self.closeBlock(position, context.currentPrice, context.timestamp)
                    await self.openBlock(.long, context.ask, context.timestamp)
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
