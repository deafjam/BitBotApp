//
//  OrderRequest.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 03.08.2026.
//

struct OrderRequest: Encodable {
    let op: String = "order.create"
    let reqId: String
    let symbol: String
    let side: String
    let qty: String
    let price: String?
    let stopPrice: String?
}
