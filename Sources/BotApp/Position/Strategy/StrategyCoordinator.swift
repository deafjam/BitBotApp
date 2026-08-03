//
//  StrategyCoordinator.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 31.07.2026.
//

actor StrategyCoordinator {
    
    private var rules: [any TradeStrategyRule] = []
    private let positionStore: PositionStore
    
    init(positionStore: PositionStore) {
        self.positionStore = positionStore
    }
    
    func setupRules( _ rules: [any TradeStrategyRule]) {
        self.rules = rules
    }
    
    /// Основной метод обработки рыночных данных
    func process(initialContext: MarketContext) async {
        // Создаем изменяемую копию контекста для цепочки правил
        var currentContext = initialContext
        
        // Поочередно пропускаем контекст через массив правил
        for rule in rules {
            
            // Вычисляем правило, передавая ему контекст, измененный ПРЕДЫДУЩИМ правилом
            let decision = await rule.evaluate(context: currentContext)
            
            switch decision {
            case .hold:
                // Условия правила не выполнены, переходим к следующему в цепочке
                continue
                
            case .close:
                // Экстренный сигнал на полное закрытие — прерываем весь пайплайн
                await positionStore.updatePosition(nil)
                return
                
            case let .action(nextStep, executionBlock):
                // 1. Выполняем логику правила и получаем измененную структуру Position
                let updatedPosition = await executionBlock()
                
                await positionStore.updatePosition(updatedPosition)
                
                // 3. ПРОВЕРКА НА ОШИБКУ: Если позиция отсутствовала и вернулся nil (ошибка открытия),
                // либо позиция была и вернулся nil (полное закрытие внутри блока) — прерываем пайплайн.
                if updatedPosition == nil {
                    return
                }
                
                // 4. Если всё успешно, мутируем контекст для следующего правила
                currentContext = currentContext.updating(position: updatedPosition)
                
                // Если цепочку нужно остановить (например, зафиксирован полный тейк-профит)
                if nextStep == .close {
                    return
                }
            }
        }
    }
}
