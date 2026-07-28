//
//  MarketBackend.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 14.07.2026.
//

import Foundation

final class MarketBackend {
    
    func fetchInstrumentsInfo(_ symbol: String) async throws -> InstrumentsInfo {
        let request = try await RequestBuilder()
            .setPath("/v5/market/instruments-info")
            .addQueryItems([
                URLQueryItem(name: "symbol", value: symbol),
                URLQueryItem(name: "category", value: "linear")
            ])
            .build()
        return try await NetworkClient.execute(request)
    }
    
    func fetchKline(symbol: String, interval: String = "1") async throws -> Kline {
        let queryItems = [
            URLQueryItem(name: "symbol", value: symbol),
            URLQueryItem(name: "category", value: "linear"),
            URLQueryItem(name: "interval", value: interval),
            URLQueryItem(name: "limit", value: "200")
        ]
        
        let request = try await RequestBuilder()
            .setPath("/v5/market/kline")
            .addQueryItems(queryItems)
            .addSignaturedHeaders(queryItems)
            .build()
        return try await NetworkClient.execute(request)
    }
}
