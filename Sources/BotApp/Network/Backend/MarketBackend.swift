//
//  MarketBackend.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 14.07.2026.
//

import Foundation

final actor MarketBackend {
    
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
}
