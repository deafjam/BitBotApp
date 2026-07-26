//
//  FuturesCommissionInfo.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 04.07.2026.
//

import Foundation

nonisolated struct FuturesCommissionInfo: Decodable {
    
    let symbol: String
    let makerCommissionRate: String
    let takerCommissionRate: String
    
    var makerValue: Double { Double(makerCommissionRate) ?? 0.0 }
    var takerValue: Double { Double(takerCommissionRate) ?? 0.0 }
}
