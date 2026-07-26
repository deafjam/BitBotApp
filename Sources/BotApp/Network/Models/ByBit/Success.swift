//
//  Success.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 14.07.2026.
//

nonisolated struct Success: Decodable {
 
    let retCode: Int
    let retMsg: String
    let result: String
}
