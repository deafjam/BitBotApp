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
    let delta3: Double
    let delta5: Double
    let ofiConfirmation: Double
    let ofiAcceleration: Double
    let deltaConfirmation: Double
    let deltaAcceleration: Double
    let imbalance: Double
    let currentATR: Double?
}

final actor SignalEngine {
    
    private let orderBook: OrderBook
    private let deltaTrades: DeltaTrades
    private let ofiCalculator: OFICalculator
    private let spoofingDetector: SpoofingDetector
    public var currentATR: Double?
    
    init(
        orderBook: OrderBook,
        deltaTrades: DeltaTrades,
        ofiCalculator: OFICalculator,
        spoofingDetector: SpoofingDetector
    ) {
        self.orderBook = orderBook
        self.deltaTrades = deltaTrades
        self.ofiCalculator = ofiCalculator
        self.spoofingDetector = spoofingDetector
    }
    
    public func calculate(now: Int64) async -> SignalResult {
        let ofi1 = await ofiCalculator.normalizedOfi(count: 1, now: now)
        let ofi3 = await ofiCalculator.normalizedOfi(count: 3, now: now)
        let ofi5 = await ofiCalculator.normalizedOfi(count: 5, now: now)
        let delta1 = await deltaTrades.normilizedDelta(last: 1, now: now)
        let delta3 = await deltaTrades.normilizedDelta(last: 3, now: now)
        let delta5 = await deltaTrades.normilizedDelta(last: 5, now: now)
        
        let ofi = ofi1 * 0.18
                + ofi3 * 0.12
                + ofi5 * 0.05
        let delta = delta1 * 0.16
                  + delta3 * 0.10
                  + delta5 * 0.04
        let ofiConfirmation = ofi1 * 0.5 + ofi3 * 0.3 + ofi5 * 0.2
        let deltaConfirmation = delta1 * 0.5 + delta3 * 0.3 + delta5 * 0.2
        
        let ofiAcceleration = ((ofi1 - ofi3) * 0.7 + (ofi3 - ofi5) * 0.3) * 0.05
        let deltaAcceleration = (delta1 - delta5) * 0.05

        let microprice = await orderBook.microprice() * 0.10
        let confirmation = (ofiConfirmation + deltaConfirmation) * 0.04
        
        var score =
            ofi
            + delta
            + confirmation
            + ofiAcceleration
            + deltaAcceleration
            + microprice
        
        let imbalance = await orderBook.imbalance()
        if imbalance.sign == ofi.sign &&
            imbalance.sign == delta.sign {
            score += imbalance * 0.10
        } else {
            score -= abs(imbalance) * 0.03
        }
        let spoof = await spoofingDetector.score()
        if spoof.sign == ofi.sign &&
            spoof.sign == delta.sign {
            score += spoof * 0.06
        } else {
            score -= abs(spoof) * 0.02
        }
        
        switch await absorption(ofi1: ofi1, delta1: delta1) {
        case .buy(let strength):
            score += strength * 0.08
        case .sell(let strength):
            score -= strength * 0.08
        default:
            break
        }
        
        let confidence = abs(tanh(score))
        score = max(-1, min(score, 1))
        
        return SignalResult(
            score: score,
            confidence: confidence,
            details: SignalDetails(
                ofi1: ofi1,
                ofi3: ofi3,
                ofi5: ofi5,
                delta1: delta1,
                delta3: delta3,
                delta5: delta5,
                ofiConfirmation: ofiConfirmation,
                ofiAcceleration: ofiAcceleration,
                deltaConfirmation: deltaConfirmation,
                deltaAcceleration: deltaAcceleration,
                imbalance: imbalance,
                currentATR: currentATR
            )
        )
    }
    
    private func absorption(ofi1: Double, delta1: Double) async -> Absorption {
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
}

nonisolated extension Double {
    
    var sign: Int {
        self > 0 ? 1 : self < 0 ? -1 : 0
    }
}
