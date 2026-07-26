//
//  Parser.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 27.05.2026.
//

import Foundation

nonisolated struct BinanceStringParser {
    
    enum Event {
        case depth(DepthUpdate)
        case trade(TradeUpdate)
        case bookTicker(BookTickerUpdate)
    }
    
    private static let depthRegex = try? NSRegularExpression(pattern: #""e":"(?<e>[^"]+)","E":(?<E>\d+),"s":"(?<s>[^"]+)","U":(?<U>\d+),"u":(?<u>\d+)"#)
    private static let depthPearRegex = try? NSRegularExpression(pattern: #"\[\s*"([^"]+)"\s*,\s*"([^"]+)"\s*\]"#)
    private static let tradeRegex = try? NSRegularExpression(pattern: #""e":"trade","E":(?<E>\d+),"s":"(?<s>[^"]+)","t":(?<t>\d+),"p":"(?<p>[^"]+)","q":"(?<q>[^"]+)".*?"T":(?<T>\d+),"m":(?<m>true|false)"#)
    private static let bookRegex = try? NSRegularExpression(pattern: #""u":(?<u>\d+),"s":"(?<s>[^"]+)".*?"b":"(?<b>[^"]+)".*?"B":"(?<B>[^"]+)".*?"a":"(?<a>[^"]+)".*?"A":"(?<A>[^"]+)""#)
    
    let scale: Scale
    
    init(scale: Scale) {
        self.scale = scale
    }
    
    func parseEvent(from json: String) -> Event? {
        
        func getData(from json: String) -> String? {
            guard let range = json.range(of: #""data":"#, options: .regularExpression) else { return nil }
            return String(json[range.upperBound...])
        }
        
        if json.contains(#"depthUpdate"#), let dataJson = getData(from: json) {
            return parseDepthUpdate(from: dataJson).map { .depth($0) }
        }
        
        if json.contains(#"trade"#), let dataJson = getData(from: json) {
            return parseTrade(from: dataJson).map { .trade($0) }
        }
        
        if json.contains(#"bookTicker"#), let dataJson = getData(from: json) {
            return parseBookTicker(from: dataJson).map { .bookTicker($0) }
        }
        
        return nil
    }
    
    private func parseDepthUpdate(from json: String) -> DepthUpdate? {
        // 1. Регулярное выражение для базовых полей
        // Ищет пары ключ-значение, игнорируя кавычки у строк
        
        guard let match = Self.depthRegex?.firstMatch(in: json, options: [], range: NSRange(json.startIndex..., in: json)) else { return nil }
        
        guard
            let eventType = extract(json: json, match: match, group: "e"),
            let eventTime = extract(json: json, match: match, group: "E").flatMap(Int64.init),
            let symbol = extract(json: json, match: match, group: "s"),
            let firstId = extract(json: json, match: match, group: "U").flatMap(Int64.init),
            let finalId = extract(json: json, match: match, group: "u").flatMap(Int64.init)
        else {
            return nil
        }
        
        // 2. Функция для парсинга массивов ["цена", "количество"]
        func parseOrders(forKey key: String) -> [Order] {
            var orders: [Order] = []
            
            // Сначала изолируем блок массива (например, всё что внутри "b":[...])
            let blockPattern = #"\"\#(key)\"\s*:\s*(\[.*?\]\])"#
            guard
                let blockRegex = try? NSRegularExpression(pattern: blockPattern, options: []),
                let blockMatch = blockRegex.firstMatch(in: json, options: [], range: NSRange(json.startIndex..., in: json)),
                let blockRange = Range(blockMatch.range(at: 1), in: json)
            else {
                return []
            }
            
            let arrayBlock = String(json[blockRange])
            
            // Ищем внутри блока пары вида ["75845.40","0.00"]
            guard let matches = Self.depthPearRegex?.matches(in: arrayBlock, options: [], range: NSRange(arrayBlock.startIndex..., in: arrayBlock)) else { return [] }
            
            for pairMatch in matches {
                if let priceRange = Range(pairMatch.range(at: 1), in: arrayBlock),
                   let qtyRange = Range(pairMatch.range(at: 2), in: arrayBlock) {
                    let price = String(arrayBlock[priceRange])
                    let qty = String(arrayBlock[qtyRange])
                    orders.append(
                        Order(
                            price: scale.scalePrice(price),
                            qty: scale.scaleQty(qty)
                        )
                    )
                }
            }
            
            return orders
        }
        
        return DepthUpdate(
            eventType: eventType,
            eventTime: eventTime,
            symbol: symbol,
            firstUpdateId: firstId,
            finalUpdateId: finalId,
            bids: parseOrders(forKey: "b"),
            asks: parseOrders(forKey: "a")
        )
    }
    
    private func parseTrade(from json: String) -> TradeUpdate? {
        guard let match = Self.tradeRegex?.firstMatch(in: json, range: NSRange(json.startIndex..., in: json)) else { return nil }
        
        guard
            let tradeId = extract(json: json, match: match, group: "t").flatMap(Int64.init),
            let price = extract(json: json, match: match, group: "p"),
            let qty = extract(json: json, match: match, group: "q"),
            let tradeTime = extract(json: json, match: match, group: "T").flatMap(Int64.init),
            let makerString = extract(json: json, match: match, group: "m")
        else {
            return nil
        }
        
        return TradeUpdate(
            tradeId: tradeId,
            price: scale.scalePrice(price),
            qty: scale.scaleQty(qty),
            side: makerString == "true" ? .sell : .buy,
            timestamp: tradeTime
        )
    }
    
    private func parseBookTicker(from json: String) -> BookTickerUpdate? {
        guard let match = Self.bookRegex?.firstMatch(in: json, range: NSRange(json.startIndex..., in: json)) else { return nil }
            
        guard
            let bid = extract(json: json, match: match, group: "b"),
            let bidQty = extract(json: json, match: match, group: "B"),
            let ask = extract(json: json, match: match, group: "a"),
            let askQty = extract(json: json, match: match, group: "A")
        else {
            return nil
        }
            
        return BookTickerUpdate(
            bid: Order(
                price: scale.scalePrice(bid),
                qty: scale.scaleQty(bidQty)
            ),
            ask: Order(
                price: scale.scalePrice(ask),
                qty: scale.scaleQty(askQty)
            )
        )
    }

    private func extract(
        json: String,
        match: NSTextCheckingResult,
        group: String
    ) -> String? {
        let nsRange = match.range(withName: group)
        guard let range = Range(nsRange, in: json) else { return nil }
        return String(json[range])
    }
}
