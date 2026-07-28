//
//  ATRCalculator.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 27.07.2026.
//

actor ATRCalculator {
    
    private let period: Int
    private var historyTR: [Double] = []
    private var lastATR: Double?
    private var lastClose: Double?
    
    public init(period: Int) {
        self.period = period
    }
    
    func fetchHistoryAndWarmUp(symbol: String, interval: String = "1") async throws {
        let history = try await MarketBackend().fetchKline(symbol: symbol, interval: interval)
            .result.list
        let sortedHistory = history.reversed()
        for candle in sortedHistory {
            _ = self.update(high: candle.high, low: candle.low, close: candle.close)
        }
    }

    /// Обновляет ATR при поступлении новой закрытой свечи
    func update(high: Double, low: Double, close: Double) -> Double? {
        defer { lastClose = close }
        
        // 1. Считаем TR
        let tr1 = high - low
        let tr2 = lastClose != nil ? abs(high - lastClose!) : 0
        let tr3 = lastClose != nil ? abs(low - lastClose!) : 0
        let currentTR = max(tr1, tr2, tr3)
        
        // 2. Считаем ATR
        if let prevATR = lastATR {
            // Формула сглаживания Уайлдера
            let newATR = (prevATR * Double(period - 1) + currentTR) / Double(period)
            lastATR = newATR
            return newATR
        } else {
            // Накопление данных для начального среднего
            historyTR.append(currentTR)
            if historyTR.count == period {
                let initialATR = historyTR.reduce(0, +) / Double(period)
                lastATR = initialATR
                return initialATR
            }
            return nil
        }
    }
}

