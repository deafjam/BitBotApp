//
//  Balance.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 18.07.2026.
//

import Foundation

nonisolated struct Balance: Decodable {
    
    struct Result: Decodable {
        
        struct Coin: Decodable {
            
            struct CoinBalance: Decodable {
                
                let availableToWithdraw: String
            }
            
            let totalAvailableBalance: String
            let coin: [CoinBalance]
            
            var totalAvailableBalanceValue: Double { Double(totalAvailableBalance) ?? 0.0 }
        }
        
        let list: [Coin]
    }
    
    let retCode: Int
    let retMsg: String
    let result: Result
    let time: Int64
}
