//
//  TickersBackend.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 26.07.2026.
//

import Foundation

final class TickersBackend {
    
    func fetchTickersInfo() async throws -> Tickers {
        let request = try await RequestBuilder()
            .setPath("/v5/market/tickers")
            .addQueryItems([URLQueryItem(name: "category", value: "linear")])
            .build()
        return try await NetworkClient.execute(request)
    }
}
