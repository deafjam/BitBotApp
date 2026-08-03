//
//  TrailingStopRule.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 27.07.2026.
//

final class TrailingStopRule: TradeStrategyRule {
    
    let id = "trailing_stop"
    private let atrTrailingMultiplier: Double // Например, 1.2
    private let minMoveMultiplier: Double // Шаг перерасчета, например, 0.2
    private let updateTrailingBlock: (Position, Double, Double, Double) async -> Position

    init(
        atrTrailingMultiplier: Double = 1.2,
        minMoveMultiplier: Double = 0.2,
        updateTrailingBlock: @escaping (Position, Double, Double, Double) async -> Position
    ) {
        self.atrTrailingMultiplier = atrTrailingMultiplier
        self.minMoveMultiplier = minMoveMultiplier
        self.updateTrailingBlock = updateTrailingBlock
    }

    func evaluate(context: MarketContext) async -> StrategyDecision {
        guard
            var position = context.position,
            let currentATR = context.signal.details.currentATR
        else {
            return .hold
        }
        
        let side = position.side
        
        // Включаем трейлинг ТОЛЬКО если позиция уже находится в БУ
        let isAtBreakeven = side == .long
            ? (position.stopPrice >= position.entryPrice)
            : (position.stopPrice <= position.entryPrice)
            
        guard isAtBreakeven else { return .hold }
        
        // 1. Проверяем, обновился ли экстремум цены (bestPrice) на минимальный шаг (0.2 * ATR)
        let currentMinMove = currentATR * minMoveMultiplier
        
        let isBestPriceUpdated = side == .long
            ? (context.currentPrice > position.bestPrice + currentMinMove)
            : (context.currentPrice < position.bestPrice - currentMinMove)
            
        // Если цена не обновила максимум/минимум существенно, ничего не меняем
        guard isBestPriceUpdated else { return .hold }
        
        // 2. Рассчитываем новую дистанцию отступа на основе текущего ATR
        let actualTrailingDistance = currentATR * atrTrailingMultiplier
        let calculatedStop = context.currentPrice - (actualTrailingDistance * side.sign)
        
        // 3. Стоп должен двигаться ТОЛЬКО в сторону прибыли
        let isStopImproving = side == .long
            ? (calculatedStop > position.stopPrice)
            : (calculatedStop < position.stopPrice)
            
        guard isStopImproving else { return .hold }
        
        // 4. Фиксируем изменения
        let oldStop = position.stopPrice
        position.bestPrice = context.currentPrice
        position.stopPrice = calculatedStop
        
        return .action(.hold) { [position] in
            let updatedPosition = await self.updateTrailingBlock(position, oldStop, calculatedStop, actualTrailingDistance)
            return updatedPosition
        }
    }
}
