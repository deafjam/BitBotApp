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
    
    private let reverseBlock: (Position, Position.Side, Double, Double, Int64) async -> Position?

    init(
        riskManager: RiskManager,
        scoreThreshold: Double = 0.8,
        atrMultiplier: Double = 2.0,
        reverseBlock: @escaping (Position, Position.Side, Double, Double, Int64) async -> Position?
    ) {
        self.riskManager = riskManager
        self.scoreThreshold = scoreThreshold
        self.atrMultiplier = atrMultiplier
        self.reverseBlock = reverseBlock
    }

    func evaluate(context: MarketContext) async -> StrategyDecision {
        guard
            let position = context.position,
            let currentATR = context.signal.details.currentATR
        else {
            return .hold
        }
        
        // 1. Проверяем условие работы ПОСЛЕ BreakevenRule.
        // Переворот разрешен только если позиция УЖЕ защищена (находится в БУ)
        let isAtBreakeven = position.side == .long
            ? (position.stopPrice >= position.entryPrice)
            : (position.stopPrice <= position.entryPrice)
        
        guard isAtBreakeven else { return .hold }
        
        // 2. Дополнительный фильтр по прибыли (P&L должен быть положительным)
        let (_, pnl) = await riskManager.unreleasedPnl(position, price: context.currentPrice)
        guard pnl > 0 else { return .hold }
        
        let stopDistance = currentATR * atrMultiplier
        
        // 3. Проверяем сигналы на переворот
        switch position.side {
        case .long:
            // Переворот LONG -> SHORT
            if context.signal.score < -scoreThreshold && context.bid > .zero {
                // Вход в шорт по цене Bid, стоп-лосс ставится ВЫШЕ цены входа
                let dynamicStop = context.bid + stopDistance
                
                return .action(.hold) { [position] in
                    return await self.reverseBlock(position, .short, context.bid, dynamicStop, context.timestamp)
                }
            }
            
        case .short:
            // Переворот SHORT -> LONG
            if context.signal.score > scoreThreshold && context.ask > .zero {
                // Вход в лонг по цене Ask, стоп-лосс ставится НИЖЕ цены входа
                let dynamicStop = context.ask - stopDistance
                
                return .action(.hold) { [position] in
                    return await self.reverseBlock(position, .long, context.ask, dynamicStop, context.timestamp)
                }
            }
        }
        
        return .hold
    }
}
