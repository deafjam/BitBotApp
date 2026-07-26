//
//  OrderBookUpdate.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 05.07.2026.
//

import Foundation

struct OrderBookUpdate {
    
    let id: Int64
    let sequence: Int64
    let symbol: String
    let bids: [Order]
    let asks: [Order]
    let isSnapshot: Bool
    let timestamp: Int64
}
