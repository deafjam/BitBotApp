//
//  FeeRate.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 05.07.2026.
//

import Foundation

nonisolated struct FeeRate: Decodable {
    
    struct Result: Decodable {
        
        struct FeeItem: Decodable {
            
            let symbol: String
            let takerFeeRate: String
            let makerFeeRate: String
            
            var takerValue: Double { Double(takerFeeRate) ?? 0.0 }
            var makerValue: Double { Double(makerFeeRate) ?? 0.0 }
        }
        
        let list: [FeeItem]
    }
    
    let retCode: Int
    let retMsg: String
    let result: Result
    let time: Int64
}
