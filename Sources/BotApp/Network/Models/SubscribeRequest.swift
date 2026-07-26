//
//  SubscribeRequest.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 05.07.2026.
//

import Foundation

nonisolated struct SubscribeRequest: Encodable {
    
    let op: String
    let args: [String]
}
