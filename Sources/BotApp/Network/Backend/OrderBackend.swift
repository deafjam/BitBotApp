//
//  OrderBackend.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 14.07.2026.
//

import Foundation

nonisolated struct CreateOrder: Encodable {
    
    enum Side: String, Encodable {
        case buy = "Buy", sell = "Sell"
    }
    
    let category = "linear"
    let symbol: String
    let side: Side
    let orderType = "Market"
    let qty: String
    
    let reduceOnly: Bool?
}

final actor OrderBackend {
    
    func create(order: CreateOrder) async throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let jsonData = try encoder.encode(order)
        let jsonBody = String(data: jsonData, encoding: .utf8)!
        let request = try await RequestBuilder()
            .setPath("/v5/order/create")
            .setMethod(.post)
            .addSignaturedBody(jsonBody: jsonBody)
            .setRawBody(jsonData)
            .build()
        try await NetworkClient.execute(request)
    }
}
