//
//  Kline.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 27.07.2026.
//

import Foundation

nonisolated struct Kline: Decodable {
    
    struct Result: Decodable {
        
        struct Kandle: Decodable {
            
            let start: Int64
            let end: Int64
            let interval: String
            let open: Double
            let close: Double
            let high: Double
            let low: Double
            let volume: Double
            let turnover: Double
            let confirm: Bool
            let timestamp: Int64
            
            init(
                start: Int64,
                end: Int64,
                interval: String,
                open: Double,
                close: Double,
                high: Double,
                low: Double,
                volume: Double,
                turnover: Double,
                confirm: Bool,
                timestamp: Int64
            ) {
                self.start = start
                self.end = end
                self.interval = interval
                self.open = open
                self.close = close
                self.high = high
                self.low = low
                self.volume = volume
                self.turnover = turnover
                self.confirm = confirm
                self.timestamp = timestamp
            }
            
            init(from decoder: Decoder) throws {
                var unkeyedContainer = try decoder.unkeyedContainer()
                    
                let startStr = try unkeyedContainer.decode(String.self)
                let openStr  = try unkeyedContainer.decode(String.self)
                let highStr  = try unkeyedContainer.decode(String.self)
                let lowStr   = try unkeyedContainer.decode(String.self)
                let closeStr = try unkeyedContainer.decode(String.self)
                let volStr   = try unkeyedContainer.decode(String.self)
                let turnStr  = try unkeyedContainer.decode(String.self)
                
                self.start = Int64(startStr) ?? 0
                self.timestamp = self.start
                self.open = Double(openStr) ?? 0.0
                self.high = Double(highStr) ?? 0.0
                self.low = Double(lowStr) ?? 0.0
                self.close = Double(closeStr) ?? 0.0
                self.volume = Double(volStr) ?? 0.0
                self.turnover = Double(turnStr) ?? 0.0
                
                self.confirm = true
                self.interval = "1"
                self.end = self.start + 60_000
            }
        }
        
        let list: [Kandle]
    }
    
    let retCode: Int
    let retMsg: String
    let result: Result
    let time: Int64
}
