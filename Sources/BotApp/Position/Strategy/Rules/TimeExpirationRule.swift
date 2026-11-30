//
//  TimeExpirationRule.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 04.08.2026.
//


import Foundation

final class TimeExpirationRule: TradeStrategyRule {
    
    let id = "time_expiration_rule"
    private let maxLifetimeMilliseconds: Int64
    private let closeBlock: (Position, Double, Int64) async -> Position?

    /// Инициализатор правила временного лимита
    /// - Parameters:
    ///   - seconds: Время удержания позиции в секундах (по умолчанию 5)
    ///   - closeBlock: Блок, отправляющий рыночный ордер на Bybit для закрытия позиции
    init(
        seconds: Double = 5.0,
        closeBlock: @escaping (Position, Double, Int64) async -> Position?
    ) {
        // Переводим в миллисекунды для сопоставления с биржевыми таймстампами
        self.maxLifetimeMilliseconds = Int64(seconds * 1000.0)
        self.closeBlock = closeBlock
    }

    func evaluate(context: MarketContext) async -> StrategyDecision {
        guard let position = context.position else { 
            return .hold 
        }
        
        // 1. Считаем, сколько миллисекунд позиция уже удерживается в рынке
        // Используем точный timestamp апдейта стакана/сокета, а не Date(), чтобы не зависеть от лагов CPU
        let positionAge = context.timestamp - position.openedTimestamp
        
        // 2. Если 5 секунд (5000 мс) еще не прошло — удерживаем
        guard positionAge >= maxLifetimeMilliseconds else { 
            return .hold 
        }
        
        print("⏰ Тайм-аут: позиция удерживается уже \(Double(positionAge) / 1000.0) сек. Принудительное закрытие.")
        
        // 3. Время истекло. Возвращаем экшен на немедленное рыночное закрытие
        return .action(.close) {
            return await self.closeBlock(position, context.currentPrice, context.timestamp)
        }
    }
}
