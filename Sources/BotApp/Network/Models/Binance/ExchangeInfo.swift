//
//  ExchangeInfo.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 28.05.2026.
//

import Foundation

nonisolated struct ExchangeInfo: Decodable, Sendable {
    
    let timezone: String
    let serverTime: Int64
    let rateLimits: [RateLimit]
    let symbols: [SymbolInfo]
    
    struct RateLimit: Decodable, Sendable {
        
        let rateLimitType: String
        let interval: String
        let intervalNum: Int
        let limit: Int
    }

    struct SymbolInfo: Decodable, Sendable {
        
        let symbol: String
        let status: String
        let baseAsset: String
        let baseAssetPrecision: Int
        let quoteAsset: String
        let quotePrecision: Int
        let quoteAssetPrecision: Int
        let baseCommissionPrecision: Int
        let quoteCommissionPrecision: Int
        let orderTypes: [String]
        let icebergAllowed: Bool
        let ocoAllowed: Bool
        let otoAllowed: Bool
        let opoAllowed: Bool
        let quoteOrderQtyMarketAllowed: Bool
        let allowTrailingStop: Bool
        let cancelReplaceAllowed: Bool
        let amendAllowed: Bool
        let pegInstructionsAllowed: Bool
        let isSpotTradingAllowed: Bool
        let isMarginTradingAllowed: Bool
        let filters: [SymbolFilter]
        let permissions: [String]
        let permissionSets: [[String]]
    }
    
    enum SymbolFilter: Decodable, Sendable {
        
        case priceFilter(minPrice: String, maxPrice: String, tickSize: String)
        case lotSize(minQty: String, maxQty: String, stepSize: String)
        case icebergParts(limit: Int)
        case marketLotSize(minQty: String, maxQty: String, stepSize: String)
        case trailingDelta(minTrailingAboveDelta: Int, maxTrailingAboveDelta: Int, minTrailingBelowDelta: Int, maxTrailingBelowDelta: Int)
        case percentPriceBySide(bidMultiplierUp: String, bidMultiplierDown: String, askMultiplierUp: String, askMultiplierDown: String, avgPriceMins: Int)
        case notional(minNotional: String, applyMinToMarket: Bool, maxNotional: String, applyMaxToMarket: Bool, avgPriceMins: Int)
        case maxNumOrders(maxNumOrders: Int)
        case maxNumOrderLists(maxNumOrderLists: Int)
        case maxNumAlgoOrders(maxNumAlgoOrders: Int)
        case maxNumOrderAmends(maxNumOrderAmends: Int)
        case unknown

        enum CodingKeys: String, CodingKey {
            case filterType
            case minPrice, maxPrice, tickSize
            case minQty, maxQty, stepSize
            case limit
            case minTrailingAboveDelta, maxTrailingAboveDelta, minTrailingBelowDelta, maxTrailingBelowDelta
            case bidMultiplierUp, bidMultiplierDown, askMultiplierUp, askMultiplierDown, avgPriceMins
            case minNotional, applyMinToMarket, maxNotional, applyMaxToMarket
            case maxNumOrders
            case maxNumOrderLists
            case maxNumAlgoOrders
            case maxNumOrderAmends
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            let type = try container.decode(String.self, forKey: .filterType)

            switch type {
            case "PRICE_FILTER":
                self = .priceFilter(
                    minPrice: try container.decode(String.self, forKey: .minPrice),
                    maxPrice: try container.decode(String.self, forKey: .maxPrice),
                    tickSize: try container.decode(String.self, forKey: .tickSize)
                )
            case "LOT_SIZE":
                self = .lotSize(
                    minQty: try container.decode(String.self, forKey: .minQty),
                    maxQty: try container.decode(String.self, forKey: .maxQty),
                    stepSize: try container.decode(String.self, forKey: .stepSize)
                )
            case "ICEBERG_PARTS":
                self = .icebergParts(limit: try container.decode(Int.self, forKey: .limit))
            case "MARKET_LOT_SIZE":
                self = .marketLotSize(
                    minQty: try container.decode(String.self, forKey: .minQty),
                    maxQty: try container.decode(String.self, forKey: .maxQty),
                    stepSize: try container.decode(String.self, forKey: .stepSize)
                )
            case "TRAILING_DELTA":
                self = .trailingDelta(
                    minTrailingAboveDelta: try container.decode(Int.self, forKey: .minTrailingAboveDelta),
                    maxTrailingAboveDelta: try container.decode(Int.self, forKey: .maxTrailingAboveDelta),
                    minTrailingBelowDelta: try container.decode(Int.self, forKey: .minTrailingBelowDelta),
                    maxTrailingBelowDelta: try container.decode(Int.self, forKey: .maxTrailingBelowDelta)
                )
            case "PERCENT_PRICE_BY_SIDE":
                self = .percentPriceBySide(
                    bidMultiplierUp: try container.decode(String.self, forKey: .bidMultiplierUp),
                    bidMultiplierDown: try container.decode(String.self, forKey: .bidMultiplierDown),
                    askMultiplierUp: try container.decode(String.self, forKey: .askMultiplierUp),
                    askMultiplierDown: try container.decode(String.self, forKey: .askMultiplierDown),
                    avgPriceMins: try container.decode(Int.self, forKey: .avgPriceMins)
                )
            case "NOTIONAL":
                self = .notional(
                    minNotional: try container.decode(String.self, forKey: .minNotional),
                    applyMinToMarket: try container.decode(Bool.self, forKey: .applyMinToMarket),
                    maxNotional: try container.decode(String.self, forKey: .maxNotional),
                    applyMaxToMarket: try container.decode(Bool.self, forKey: .applyMaxToMarket),
                    avgPriceMins: try container.decode(Int.self, forKey: .avgPriceMins)
                )
            case "MAX_NUM_ORDERS":
                self = .maxNumOrders(maxNumOrders: try container.decode(Int.self, forKey: .maxNumOrders))
            case "MAX_NUM_ORDER_LISTS":
                self = .maxNumOrderLists(maxNumOrderLists: try container.decode(Int.self, forKey: .maxNumOrderLists))
            case "MAX_NUM_ALGO_ORDERS":
                self = .maxNumAlgoOrders(maxNumAlgoOrders: try container.decode(Int.self, forKey: .maxNumAlgoOrders))
            case "MAX_NUM_ORDER_AMENDS":
                self = .maxNumOrderAmends(maxNumOrderAmends: try container.decode(Int.self, forKey: .maxNumOrderAmends))
            default:
                self = .unknown
            }
        }
    }
}

nonisolated extension ExchangeInfo.SymbolFilter {
    
    var priceFilterValues: (minPrice: String, maxPrice: String, tickSize: String)? {
        guard case let .priceFilter(min, max, tick) = self else { return nil }
        return (min, max, tick)
    }
    
    var lotSizeValues: (minQty: String, maxQty: String, stepSize: String)? {
        guard case let .lotSize(minQty, maxQty, stepSize) = self else { return nil }
        return (minQty, maxQty, stepSize)
    }
}
