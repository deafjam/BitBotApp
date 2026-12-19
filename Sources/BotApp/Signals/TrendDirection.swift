//
//  TrendDirection.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 14.09.2026.
//


enum TrendDirection: String {
    case long = "LONG"
    case short = "SHORT"
    case flat = "FLAT"
}

actor TrendCalculator {
    
    private let period: Int
    private var historyPrices: [Double] = []
    private var lastEMA: Double?
    
    public init(period: Int = 200) {
        self.period = period
    }
    
    /// Загружает историю свечей и прогревает калькулятор тренда
    func fetchHistoryAndWarmUp(symbol: String, interval: String = "15") async throws {
        let history = try await MarketBackend().fetchKline(symbol: symbol, interval: interval)
            .result.list
        let sortedHistory = history.reversed()
        
        for candle in sortedHistory {
            // Для тренда по MA обычно используют цену закрытия (close)
            _ = self.update(currentPrice: candle.close)
        }
    }
    
    /// Обновляет тренд при поступлении новой закрытой свечи и возвращает текущее направление
    func update(currentPrice: Double) -> TrendDirection {
        // 1. Расчет EMA
        if let prevEMA = lastEMA {
            // Формула EMA: (Close - PrevEMA) * Multiplier + PrevEMA
            let multiplier = 2.0 / Double(period + 1)
            let newEMA = (currentPrice - prevEMA) * multiplier + prevEMA
            lastEMA = newEMA
        } else {
            // Накопление данных для начального SMA, которое станет базой для EMA
            historyPrices.append(currentPrice)
            if historyPrices.count == period {
                let initialSMA = historyPrices.reduce(0, +) / Double(period)
                lastEMA = initialSMA
            }
            return .flat // Пока идет прогрев, тренд неопределен
        }
        
        // 2. Определение направления тренда
        guard let currentEMA = lastEMA else { return .flat }
        
        // Добавляем минимальный фильтр шума (люфт в 0.02%), чтобы избежать ложных сигналов во флэте
        let threshold = currentEMA * 0.0002
        
        if currentPrice > (currentEMA + threshold) {
            return .long
        } else if currentPrice < (currentEMA - threshold) {
            return .short
        } else {
            return .flat
        }
    }
    
    /// Быстрый метод для получения текущего тренда без обновления данных
    func getCurrentTrend(currentPrice: Double) -> TrendDirection {
        guard let currentEMA = lastEMA else { return .flat }
        let threshold = currentEMA * 0.0002
        
        if currentPrice > (currentEMA + threshold) {
            return .long
        } else if currentPrice < (currentEMA - threshold) {
            return .short
        } else {
            return .flat
        }
    }
}
