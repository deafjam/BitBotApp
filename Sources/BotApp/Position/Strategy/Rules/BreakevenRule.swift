//
//  BreakevenRule.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 27.07.2026.
//

final class BreakevenRule: TradeStrategyRule {
    
    let id = "breakeven_rule"
    private let riskManager: RiskManager
    
    private let atrMultiplier: Double
    private let updateBlock: (Position, Double, Double, Double) async -> Position

    init(
        atrMultiplier: Double = 1.3,
        riskManager: RiskManager,
        updateBlock: @escaping (Position, Double, Double, Double) async -> Position
    ) {
        self.atrMultiplier = atrMultiplier
        self.riskManager = riskManager
        self.updateBlock = updateBlock
    }

    func evaluate(context: MarketContext) async -> StrategyDecision {
        guard
            var position = context.position,
            let currentATR = context.signal.details.currentATR
        else {
            return .hold
        }
        
        // 1. Проверяем, что позиция еще НЕ в безубытке
        let isAlreadyAtBreakeven = position.side == .long
            ? (position.stopPrice >= position.entryPrice)
            : (position.stopPrice <= position.entryPrice)
            
        guard !isAlreadyAtBreakeven else { return .hold }
        
        // 2. Рассчитываем чистый профит в пунктах цены
        let profitPoints = position.side == .long
            ? (context.currentPrice - position.entryPrice)
            : (position.entryPrice - context.currentPrice)
            
        // 3. Условие активации: профит в пунктах должен быть больше или равен целевому ATR-порогу
        guard profitPoints >= currentATR * atrMultiplier else { return .hold }
        
        let fee = riskManager.fee
                
        let calculatedStop: Double = {
            if position.side == .long {
                // Для лонга цена выхода должна быть ВЫШЕ цены входа, чтобы покрыть обе комиссии
                return position.entryPrice * ((1.0 + fee) / (1.0 - fee))
            } else {
                // Для шорта цена выхода должна быть НИЖЕ цены входа
                return position.entryPrice * ((1.0 - fee) / (1.0 + fee))
            }
        }()
        
        // Используем универсальный метод округления до знаков биржи
        let roundedStop = calculatedStop.roundedTo(places: 1)
        
        guard
            (position.side == .short && roundedStop <= position.stopPrice) || (position.side == .long && roundedStop >= position.stopPrice)
        else {
            return .hold
        }
        
        // 4. Устанавливаем стоп на уровень цены входа +- комиссия
        let oldStop = position.stopPrice
        position.stopPrice = roundedStop
        
        return .action(.hold) {
            return await self.updateBlock(position, context.currentPrice, oldStop, roundedStop)
        }
    }
}
