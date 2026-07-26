//
//  Commission.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 04.07.2026.
//

import Foundation

nonisolated struct AccountCommission: Decodable, Sendable {
    
    struct CommissionRates: Decodable {
        let maker: String
        let taker: String
        let buyer: String
        let seller: String
        
        var makerValue: Double { Double(maker) ?? 0.0 }
        var takerValue: Double { Double(taker) ?? 0.0 }
        var buyerValue: Double { Double(buyer) ?? 0.0 }
        var sellerValue: Double { Double(seller) ?? 0.0 }
    }
    
    let symbol: String
    let standardCommission: CommissionRates
}
