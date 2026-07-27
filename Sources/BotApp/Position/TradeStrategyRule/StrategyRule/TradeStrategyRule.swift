//
//  TradeStrategyRule.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 27.07.2026.
//

enum StrategyDecision {
    case hold
    case action(TradeAction, runExecution: () async -> Void)
}

protocol TradeStrategyRule: AnyObject {
    var id: String { get }
    func evaluate(context: MarketContext) async -> StrategyDecision
}
