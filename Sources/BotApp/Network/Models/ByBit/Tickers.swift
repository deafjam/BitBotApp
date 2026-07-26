//
//  FeeRate.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 05.07.2026.
//

import Foundation

nonisolated struct Tickers: Decodable {
    
    struct Result: Decodable {
        
        struct Ticker: Decodable {
            
            let symbol: String
            let lastPrice: String
            let turnover24h: String
            let volume24h: String
            
            var turnover24hValue: Double { Double(turnover24h) ?? 0.0 }
            var volume24hValue: Double { Double(volume24h) ?? 0.0 }
        }
        
        let list: [Ticker]
    }
    
    let retCode: Int
    let retMsg: String
    let result: Result
    let time: Int64
}
