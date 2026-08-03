//
//  StrategyDecision.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 31.07.2026.
//


enum StrategyDecision {
    case hold
    case close
    case action(NextStep, () async -> Position?)
    
    enum NextStep {
        case hold
        case close
    }
}
