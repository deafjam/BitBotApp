//
//  DepthUpdate.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 27.05.2026.
//

import Foundation

struct DepthUpdate {
    
    let eventType: String
    let eventTime: Int64
    let symbol: String
    let firstUpdateId: Int64
    let finalUpdateId: Int64
    let bids: [Order]
    let asks: [Order]
}
