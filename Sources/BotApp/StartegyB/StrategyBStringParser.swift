//
//  StrategyBStringParser.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 19.12.2026.
//

import Foundation

struct StrategyBStringParser {
    
    enum Event {
        case kline([String: Kline.Result.Kandle]?)
    }
    
    func parseEvent(from json: String) -> Event? {
        if json.contains("kline") {
            return parseKline(from: json).map { .kline($0) }
        }
        return nil
    }
    
    private func parseKline(from json: String) -> [String: Kline.Result.Kandle]? {
        guard
            let data = json.data(using: .utf8),
            let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let topic = root["topic"] as? String,
            topic.hasPrefix("kline."),
            let symbolSub = topic.split(separator: ".").last,
            let dataDict = root["data"] as? [[String: Any]],
            let start = dataDict.first?["start"] as? Int64,
            let end = dataDict.first?["end"] as? Int64,
            let interval = dataDict.first?["interval"] as? String,
            let open = dataDict.first?["open"] as? String,
            let close = dataDict.first?["close"] as? String,
            let high = dataDict.first?["high"] as? String,
            let low = dataDict.first?["low"] as? String,
            let volume = dataDict.first?["volume"] as? String,
            let turnover = dataDict.first?["turnover"] as? String,
            let confirm = dataDict.first?["confirm"] as? Bool,
            let timestamp = dataDict.first?["timestamp"] as? Int64
                else {
            return nil
        }
        
        let symbol = String(symbolSub)
        
        return [symbol: Kline.Result.Kandle(
            start: start,
            end: end,
            interval: interval,
            open: Double(open) ?? 0.0,
            close: Double(close) ?? 0.0,
            high: Double(high) ?? 0.0,
            low: Double(low) ?? 0.0,
            volume: Double(volume) ?? 0.0,
            turnover: Double(turnover) ?? 0.0,
            confirm: confirm,
            timestamp: timestamp
        )]
    }
}
