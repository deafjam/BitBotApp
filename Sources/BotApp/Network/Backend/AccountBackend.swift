//
//  AccountBackend.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 14.07.2026.
//

import Foundation

final class AccountBackend {
    
    func fetchFeeRate(symbol: String) async throws -> FeeRate {
        let queryItems = [
            URLQueryItem(name: "symbol", value: symbol),
            URLQueryItem(name: "category", value: "linear")
        ]
        
        let request = try await RequestBuilder()
            .setPath("/v5/account/fee-rate")
            .addQueryItems(queryItems)
            .addSignaturedHeaders(queryItems)
            .build()
        return try await NetworkClient.execute(request)
    }
    
    func fetchAvailableBalance(coin: String) async throws -> Balance {
        let queryItems = [
            URLQueryItem(name: "accountType", value: "UNIFIED"),
            URLQueryItem(name: "coin", value: coin)
        ]
        
        let request = try await RequestBuilder()
            .setPath("/v5/account/wallet-balance")
            .addQueryItems(queryItems)
            .addSignaturedHeaders(queryItems)
            .build()
        return try await NetworkClient.execute(request)
    }
}
