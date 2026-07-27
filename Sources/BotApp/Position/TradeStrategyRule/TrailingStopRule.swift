//
//  TrailingStopRule.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 27.07.2026.
//

final class TrailingStopRule: TradeStrategyRule {
    
    let id = "trailing_stop"
    private let riskManager: RiskManager
    private let trailingRatio: Double
    
    private let updateTrailingBlock: (Position, Double, Double, Double) async -> Void

    init(
        riskManager: RiskManager,
        trailingRatio: Double = 0.8,
        updateTrailingBlock: @escaping (Position, Double, Double, Double) async -> Void
    ) {
        self.riskManager = riskManager
        self.trailingRatio = trailingRatio
        self.updateTrailingBlock = updateTrailingBlock
    }

    func evaluate(context: MarketContext) async -> StrategyDecision {
        guard
            var position = context.position,
            let calculation = TrailingCalculator.calculate(
                position: position,
                currentPrice: context.currentPrice,
                trailingRatio: trailingRatio
            )
        else {
            return .hold
        }
        
        let oldStop = position.stopPrice
        
        // 3. Обновляем локальную копию структуры
        position.bestPrice = calculation.newBestPrice
        position.stopPrice = calculation.newStopPrice
        
        // 4. Возвращаем решение. Так как трейлинг — это модификация, а не закрытие/открытие,
        // мы возвращаем .hold (чтобы дать шанс отработать логике Доливки или Реверса ниже по пайплайну),
        // но при этом передаем блок выполнения, который зафиксирует новый стоп в Акторе.
        return .action(.hold) { [position] in
            await self.updateTrailingBlock(position, oldStop, calculation.newStopPrice, calculation.actualTrailing)
        }
    }
}

struct TrailingCalculator {
    
    struct Result {
        
        let newStopPrice: Double
        let newBestPrice: Double
        let actualTrailing: Double
    }
    
    static func calculate(
        position: Position,
        currentPrice: Double,
        trailingRatio: Double = 0.8
    ) -> Result? {
        let side = position.side
        
        // 1. Проверяем состояние безубытка
        let isAtBreakeven = side == .long
            ? (position.stopPrice >= position.entryPrice)
            : (position.stopPrice <= position.entryPrice)
        
        let initialStopDistance = abs(position.entryPrice - position.stopPrice)
        
        // 2. Динамический отступ трейлинга в зависимости от БУ и доливок
        let actualTrailing: Double = {
            switch position.additions {
            case 0: return isAtBreakeven ? (initialStopDistance * 0.50) : (initialStopDistance * trailingRatio)
            case 1: return initialStopDistance * 0.40
            case 2: return initialStopDistance * 0.30
            case 3: return initialStopDistance * 0.20
            default: return initialStopDistance * 0.10
            }
        }()
        
        // 3. Динамический минимальный шаг для обновления лучшей цены
        let isAggressive = isAtBreakeven || position.additions > 0
        let currentMinMove = isAggressive ? (initialStopDistance * 0.05) : (initialStopDistance * 0.20)
        
        // Проверяем, обновился ли экстремум цены с учетом минимального шага
        let isBestPriceUpdated = side == .long
            ? (currentPrice > position.bestPrice + currentMinMove)
            : (currentPrice < position.bestPrice - currentMinMove)
        
        guard isBestPriceUpdated else { return nil }
        
        // 4. Вычисляем потенциальный новый стоп
        let calculatedStop = currentPrice - (actualTrailing * side.sign)
        
        let newStop = side == .long
            ? max(position.stopPrice, calculatedStop)
            : min(position.stopPrice, calculatedStop)
        
        // Стоп должен двигаться только в сторону прибыли
        guard (side == .long && newStop > position.stopPrice) ||
              (side == .short && newStop < position.stopPrice) else { return nil }
        
        return Result(newStopPrice: newStop, newBestPrice: currentPrice, actualTrailing: actualTrailing)
    }
}
