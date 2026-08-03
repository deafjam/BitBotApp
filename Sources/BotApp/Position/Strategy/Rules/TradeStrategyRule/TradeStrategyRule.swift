//
//  TradeStrategyRule.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 27.07.2026.
//

protocol TradeStrategyRule: AnyObject {
    var id: String { get }
    func evaluate(context: MarketContext) async -> StrategyDecision
}
