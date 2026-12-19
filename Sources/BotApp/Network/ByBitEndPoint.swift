//
//  ByBitEndPoint.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 05.07.2026.
//

import Foundation

nonisolated enum ByBitMarketType {

    case mainnet
    case testnet
    
    var endpoint: ByBitEndPoint {
        switch self {
        case .mainnet: return .mainnet
        case .testnet: return .testnet
        }
    }
    
    var keys: ByBitApiKeys {
        switch self {
        case .mainnet:
            return .mainnet
        case .testnet:
            return .testnet
        }
    }
}

nonisolated struct ByBitApiKeys {
 
    let apiKey: String
    let secretKey: String
    
    static let mainnet = ByBitApiKeys(
        apiKey: "Ndw1NXwBK5SPMTV77h",
        secretKey: "PZd5P0baQQrPqOFYUOe9iF4yCoS4HbfjIFHE"
    )
    static let testnet = ByBitApiKeys(
        apiKey: "vKDvA588e4hUYap6p4",
        secretKey: "3VShuZbfd7aQgSuKyq8clOhztp1Ab5sZilA2"
    )
}

nonisolated struct ByBitEndPoint {
    
    let rest: String
    let ws: String
    let privateWs: String
    
    static let mainnet = ByBitEndPoint(
        rest: "api.bybit.com",
        ws: "wss://stream.bybit.com/v5/public/linear",
        privateWs: "wss://stream.bybit.com/v5/private"
    )
    
    static let testnet = ByBitEndPoint(
        rest: "api-testnet.bybit.com",
        ws: "wss://stream-testnet.bybit.com/v5/public/linear",
        privateWs: "wss://stream-testnet.bybit.com/v5/private"
    )
}
