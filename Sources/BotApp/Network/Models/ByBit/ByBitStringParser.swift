//
//  Parser.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 27.05.2026.
//

import Foundation

nonisolated struct ByBitStringParser {
    
    enum Event {
        case depth(OrderBookUpdate)
        case trade([TradeUpdate])
        case execution(Execution)
        case position(Position)
        case kline(Kline.Result.Kandle)
    }
    
    private let scale: Scale
    
    init(scale: Scale) {
        self.scale = scale
    }
    
    func parseEvent(from json: String) -> Event? {
        if json.contains("orderbook") {
            return parseDepthUpdate(from: json).map { .depth($0) }
        }
        
        if json.contains("publicTrade") {
            return .trade(parseTrade(from: json))
        }
        
        if json.contains("execution") {
            return parseExecution(from: json).map { .execution($0) }
        }
        
        if json.contains("position") {
            return parsePosition(from: json).map { .position($0) }
        }
        
        if json.contains("kline") {
            return parseKline(from: json).map { .kline($0) }
        }
        
        return nil
    }
    
    private func parseDepthUpdate(from json: String) -> OrderBookUpdate? {
        guard
            let data = json.data(using: .utf8),
            let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
            let type = json["type"] as? String,
            let timestamp = json["ts"] as? Int64,
            let dataDict = json["data"] as? [String: Any],
            let id = dataDict["u"] as? Int64,
            let seq = dataDict["seq"] as? Int64,
            let symbol = dataDict["s"] as? String
        else {
            return nil
        }
        
        func parseLevels(_ rawLevels: [[Any]]?) -> [Order] {
            guard let rawLevels = rawLevels else { return [] }
            return rawLevels.compactMap { level -> Order? in
                guard level.count >= 2,
                      let priceString = level[0] as? String,
                      let qtyString = level[1] as? String
                else {
                    return nil
                }
                
                return Order(
                    price: scale.scalePrice(priceString),
                    qty: scale.scaleQty(qtyString)
                )
            }
        }
        
        let rawBids = dataDict["b"] as? [[Any]]
        let rawAsks = dataDict["a"] as? [[Any]]
        
        let bids = parseLevels(rawBids)
        let asks = parseLevels(rawAsks)
        
        
        return OrderBookUpdate(
            id: id,
            sequence: seq,
            symbol: symbol,
            bids: bids,
            asks: asks,
            isSnapshot: type == "snapshot",
            timestamp: timestamp
        )
    }
    
    private func parseTrade(from json: String) -> [TradeUpdate] {
        guard
            let data = json.data(using: .utf8),
            let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
            let dataArray = json["data"] as? [[String: Any]]
        else {
            return []
        }
        
        return dataArray.compactMap { item in
            guard let timestamp = item["T"] as? Int64,
                  let sideString = item["S"] as? String,
                  let qtyString = item["v"] as? String,
                  let priceString = item["p"] as? String,
                  let sequence = item["seq"] as? Int64
            else {
                return nil
            }
            
            return TradeUpdate(
                tradeId: sequence,
                price: scale.scalePrice(priceString),
                qty: scale.scaleQty(qtyString),
                side: sideString.lowercased() == "buy" ? .buy : .sell,
                timestamp: timestamp
            )
        }
    }
    
    private func parseExecution(from json: String) -> Execution? {
        guard
            let data = json.data(using: .utf8),
            let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
            let dataDict = json["data"] as? [[String: Any]],
            let id = dataDict.first?["execId"] as? String,
            let symbol = dataDict.first?["symbol"] as? String,
            let side = dataDict.first?["side"] as? String,
            let execPrice = dataDict.first?["execPrice"] as? String,
            let execQty = dataDict.first?["execQty"] as? String,
            let execFee = dataDict.first?["execFee"] as? String,
            let execPnl = dataDict.first?["execPnl"] as? String
        else {
            return nil
        }
        
        return Execution(
            id: id,
            symbol: symbol,
            side: side,
            price: Double(execPrice) ?? 0.0,
            qty: Double(execQty) ?? 0.0,
            fee: Double(execFee) ?? 0.0,
            pnl: Double(execPnl) ?? 0.0
        )
    }
    
    private func parsePosition(from json: String) -> Position? {
        guard
            let data = json.data(using: .utf8),
            let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
            let dataDict = json["data"] as? [[String: Any]],
            let symbol = dataDict.first?["symbol"] as? String,
            let side = dataDict.first?["side"] as? String?,
            let size = dataDict.first?["size"] as? String,
            let entryPrice = dataDict.first?["entryPrice"] as? String,
            let unrealisedPnl = dataDict.first?["unrealisedPnl"] as? String
        else {
            return nil
        }
        
        return Position(
            id: UUID().uuidString,
            symbol: symbol,
            side: side?.lowercased() == "buy" ? .long : .short,
            entryPrice: Double(entryPrice) ?? 0.0,
            bestPrice: Double(entryPrice) ?? 0.0,
            qty: Double(size) ?? 0.0,
            unrealisedPnl: Double(unrealisedPnl) ?? 0.0,
            openedTimestamp: 0,
            firstEntryPrice: Double(entryPrice) ?? 0.0
        )
    }
    
    private func parseKline(from json: String) -> Kline.Result.Kandle? {
        guard
            let data = json.data(using: .utf8),
            let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
            let dataDict = json["data"] as? [[String: Any]],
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
        
        return Kline.Result.Kandle(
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
        )
    }
}
