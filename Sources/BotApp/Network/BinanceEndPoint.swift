//
//  BinanceEndPoint.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 05.07.2026.
//

import Foundation

nonisolated enum MarketType {
    case spot
    case futures
    
    var endpoint: BinanceEndPoint {
        switch self {
        case .spot:
            return .spot
        case .futures:
            return .futures
        }
    }
    
    var apiPath: String {
        switch self {
        case .spot:
            return "/api/v3"
        case .futures:
            return "/fapi/v1"
        }
    }
}

nonisolated struct BinanceEndPoint {
    
    let rest: String
    let ws: String
    
    static let spot = BinanceEndPoint(
        rest: "api.binance.com",
        ws: "wss://stream.binance.com:9443"
    )
    
    static let futures = BinanceEndPoint(
        rest: "fapi.binance.com",
        ws: "wss://fstream.binance.com:9443"
    )
}
