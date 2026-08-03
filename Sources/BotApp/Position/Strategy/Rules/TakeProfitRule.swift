//
//  TakeProfitRule.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 28.07.2026.
//

/*
    В HFT и скальпинге фиксация прибыли по фиксированному тейку (кратному ATR) —
    это единственный способ забрать деньги с рынка до того, как импульс развернется
    обратно. Лучшая стратегия — закрывать часть позиции (например, 50%) по тейку,
    а остаток отпускать под трал. Но для простоты текущей архитектуры сделаем
    правило, которое может закрывать позицию полностью при достижении цели,
    заданной в ATR.
 */

import Foundation

final class TakeProfitRule: TradeStrategyRule {
    
    let id = "take_profit_rule"
    private let atrMultiplier: Double
    private let closeRatio: Double
    private let closeBlock: (Position, Double, Int64) async -> Position

    /// Инициализатор правила
    /// - Parameters:
    ///   - atrMultiplier: Во сколько раз цена должна пройти больше ATR (например, 1.5 или 2.0)
    ///   - closeBlock: Блок, который отправляет рыночный ордер на биржу для закрытия позиции
    init(
        atrMultiplier: Double = 1.5, // Тейк = 1.5 * ATR (при стопе 2.0 * ATR это дает отличное соотношение)
        closeRatio: Double = 0.5,
        closeBlock: @escaping (Position, Double, Int64) async -> Position
    ) {
        self.atrMultiplier = atrMultiplier
        self.closeRatio = closeRatio
        self.closeBlock = closeBlock
    }

    func evaluate(context: MarketContext) async -> StrategyDecision {
        guard
            var position = context.position,
            let currentATR = context.signal.details.currentATR,
            position.qty > 0,
            !position.isTakeProfitTriggered
        else {
            return .hold
        }
        
        // 1. Рассчитываем чистый профит в пунктах цены
        let profitPoints = position.side == .long
        ? (context.currentPrice - position.entryPrice)
        : (position.entryPrice - context.currentPrice)
        
        let targetProfitDistance = currentATR * atrMultiplier
        
        guard profitPoints >= targetProfitDistance else { return .hold }
        
        // 2. Считаем, сколько именно лотов/монет нужно закрыть прямо сейчас
        let qtyToClose = (position.qty * closeRatio).roundedTo(places: 3)
        guard qtyToClose > 0 else { return .hold }
        
        // 3. Вычисляем остаток, который должен остаться в системе после закрытия
        let remainingQty = (position.qty - qtyToClose).roundedTo(places: 3)
        
        // 4. Обновляем флаг триггера и ОСТАТОК объема в нашей структуре
        position.isTakeProfitTriggered = true
        position.qty = qtyToClose
        
        let isFullClose = remainingQty <= 0 || closeRatio >= 1.0
        let nextStep: StrategyDecision.NextStep = isFullClose ? .close : .hold
        
        return .action(nextStep) { [position] in
            // Передаем в блок qtyToClose, чтобы коннектор знал, сколько продать/купить на бирже
            let updatedPosition = await self.closeBlock(position, context.currentPrice, context.timestamp)
            
            // Если позиция закрыта полностью, возвращаем nil для координатора
            return isFullClose ? nil : updatedPosition
        }
    }
}

extension Double {
    /// Округляет Double до указанного количества знаков после запятой
    func roundedTo(places: Int) -> Double {
        let divisor = pow(10.0, Double(places))
        return (self * divisor).rounded() / divisor
    }
}
