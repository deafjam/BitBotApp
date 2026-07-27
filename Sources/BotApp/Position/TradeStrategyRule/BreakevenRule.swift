//
//  BreakevenRule.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 27.07.2026.
//

final class BreakevenRule: TradeStrategyRule {
    
    let id = "breakeven_rule"
    private let minPnlPercentage: Double
    private let riskManager: RiskManager
    private let updateBlock: (Position, Double) async -> Void

    init(
        minPnlPercentage: Double = 0.006,
        riskManager: RiskManager,
        updateBlock: @escaping (Position, Double) async -> Void
    ) {
        self.minPnlPercentage = minPnlPercentage
        self.riskManager = riskManager
        self.updateBlock = updateBlock
    }

    func evaluate(context: MarketContext) async -> StrategyDecision {
        guard
            let position = context.position,
            shouldMomentumDown(context.signal.details, position: position, price: context.currentPrice)
        else {
            return .hold
        }
        
        let (_, pnl) = await riskManager.unreleasedPnl(position, price: context.currentPrice)
        guard pnl >= minPnlPercentage else { return .hold }
        return .action(.hold) {
            await self.updateBlock(position, context.currentPrice)
        }
    }
    
    private func shouldMomentumDown(_ details: SignalDetails, position: Position, price: Double) -> Bool {
        let ofi = abs(Double(details.ofi1))
        let delta = abs(Double(details.delta1))
        let acceleration = (details.ofiAcceleration + details.deltaAcceleration) * 0.05
        let confirmation = details.ofiConfirmation * details.deltaConfirmation
        let imbalance = abs(Double(details.imbalance))
        
        let momentum = ofi * 0.35 + delta * 0.35 + acceleration * 0.15 + confirmation * 0.10 + imbalance * 0.05
        let fading = details.ofi1 < details.ofi3 * 0.5
        let volumeDrying = details.delta1 < details.delta3 * 0.5
        
        return fading &&
               volumeDrying &&
               momentum < 0.15
    }
}
