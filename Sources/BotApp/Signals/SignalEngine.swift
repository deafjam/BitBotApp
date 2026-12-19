//
//  SignalEngine.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 30.06.2026.
//

import Foundation

enum Absorption {
    case none
    case buy(Double)
    case sell(Double)
}

struct SignalResult {
    let score: Double
    let confidence: Double
    let details: SignalDetails
}

struct SignalDetails: Sendable {
    
    let ofi1: Double
    let ofi3: Double
    let ofi5: Double
    let delta1: Double
    let delta5: Double
    let currentATR: Double?
    let currentTrend: TrendDirection
}

final actor SignalEngine {
    
    private let orderBook: OrderBook
    private let deltaTrades: DeltaTrades
    private let ofiCalculator: OFICalculator
    private let spoofingDetector: SpoofingDetector
    private let bookPressure: BookPressureCalculator
    public var currentATR: Double?
    public var currentTrend: TrendDirection = .flat
    
    init(
        orderBook: OrderBook,
        deltaTrades: DeltaTrades,
        ofiCalculator: OFICalculator,
        spoofingDetector: SpoofingDetector,
        bookPressure: BookPressureCalculator
    ) {
        self.orderBook = orderBook
        self.deltaTrades = deltaTrades
        self.ofiCalculator = ofiCalculator
        self.spoofingDetector = spoofingDetector
        self.bookPressure = bookPressure
    }
    
    public func calculate(now: Int64) async -> SignalResult {
        let ofi1 = await ofiCalculator.normalizedOfi(count: 1, now: now)
        let ofi3 = await ofiCalculator.normalizedOfi(count: 3, now: now)
        let ofi5 = await ofiCalculator.normalizedOfi(count: 5, now: now)
        
        let delta1 = await deltaTrades.normilizedDelta(last: 1, now: now)
        let delta5 = await deltaTrades.normilizedDelta(last: 5, now: now)
        
        // Поток агрессивных действий
        let flow =
              ofi1 * 0.50
            + ofi3 * 0.30
            + ofi5 * 0.10
            + delta1 * 0.10

        // Ускорение потока
        let momentum = tanh(((ofi1 - ofi3) * 0.7 + (delta1 - delta5) * 0.3) * 2.0)

        // Ликвидность стакана
        let imbalance = await orderBook.imbalance()
        
        let pressure100 = await bookPressure.pressure(last: 100, now: now)
        let pressure300 = await bookPressure.pressure(last: 300, now: now)
        let pressure1000 = await bookPressure.pressure(last: 1000, now: now)
        
        let bookPressure =
            pressure100 * 0.55
            + pressure300 * 0.30
            + pressure1000 * 0.15
        
        let liquidity =
            imbalance * 0.60
            + bookPressure * 0.40
        
        // 4. Цена внутри спреда
        let microprice = await orderBook.microprice()
        
        // 5. Spoofing
        let spoof = await spoofingDetector.score()
        
        var score =
            flow * 0.40
            + momentum * 0.15
            + liquidity * 0.15
            + microprice * 0.20
            + spoof * 0.10
        
        
        // 6. Absorption
        switch await absorption(ofi1: ofi1, delta1: delta1) {
        case .buy(let strength):
            score += strength * 0.20
        case .sell(let strength):
            score -= strength * 0.20
        case .none:
            break
        }
        
        score = max(-1, min(score, 1))
        let confidence = abs(tanh(score * 1.5))
        
        return SignalResult(
            score: score,
            confidence: confidence,
            details: SignalDetails(
                ofi1: ofi1,
                ofi3: ofi3,
                ofi5: ofi5,
                delta1: delta1,
                delta5: delta5,
                currentATR: currentATR,
                currentTrend: currentTrend
            )
        )
    }
    
    private func absorption(ofi1: Double, delta1: Double) async -> Absorption {
        guard abs(ofi1) > 0.4 || abs(delta1) > 0.4 else { return .none }
        guard ofi1 * delta1 < 0 else { return .none }
        let strength = abs(ofi1 - delta1) / 2
        
        if delta1 > 0 {
            return .buy(strength)
        } else {
            return .sell(strength)
        }
    }
    
    func update(_ update: OrderBookUpdate) async {
        await ofiCalculator.update(
            bids: update.bids,
            asks: update.asks,
            eventTime: update.timestamp
        )
        await spoofingDetector.update(
            bids: update.bids,
            asks: update.asks,
            eventTime: update.timestamp
        )
    }
    
    func update(_ update: [TradeUpdate]) async {
        await deltaTrades.update(update)
    }
    
    func update(_ currentATR: Double?) async {
        self.currentATR = currentATR
    }
    
    func update(_ currentTrend: TrendDirection) async {
        self.currentTrend = currentTrend
    }
}

nonisolated extension Double {
    
    var sign: Int {
        self > 0 ? 1 : self < 0 ? -1 : 0
    }
}
