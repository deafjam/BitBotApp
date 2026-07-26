//
//  InstrumentsInfo.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 05.07.2026.
//

import Foundation

nonisolated struct InstrumentsInfo: Decodable {
    
    struct Result: Decodable {
        
        struct MarketSymbol: Decodable {
            
            struct LeverageFilter: Decodable {
                
                let minLeverage: String
                let maxLeverage: String
                let leverageStep: String
            }
            
            struct PriceFilter: Decodable {
                
                let minPrice: String
                let maxPrice: String
                let tickSize: String
            }

            struct LotSizeFilter: Decodable {
                
                let maxOrderQty: String
                let minOrderQty: String
                let qtyStep: String
                let postOnlyMaxOrderQty: String
                let maxMktOrderQty: String
                let minNotionalValue: String
                
                var qtyStepValue: Double { Double(qtyStep) ?? 0.0 }
            }

            struct RiskParameters: Decodable {
                
                let priceLimitRatioX: String
                let priceLimitRatioY: String
                
                enum CodingKeys: String, CodingKey {
                    case priceLimitRatioX = "priceLimitRatioX"
                    case priceLimitRatioY = "priceLimitRatioY"
                }
            }
            
            let symbol: String
            let contractType: String
            let status: String
            let baseCoin: String
            let quoteCoin: String
            let launchTime: String
            let deliveryTime: String
            let deliveryFeeRate: String
            let priceScale: String
            let leverageFilter: LeverageFilter
            let priceFilter: PriceFilter
            let lotSizeFilter: LotSizeFilter
            let unifiedMarginTrade: Bool
            let fundingInterval: Int
            let settleCoin: String
            let copyTrading: String
            let upperFundingRate: String
            let lowerFundingRate: String
            let isPreListing: Bool
            let preListingInfo: String? // Опциональный, так как в JSON пришел null
            let riskParameters: RiskParameters
            let displayName: String
            let symbolType: String
            let forbidUplWithdrawal: Bool
            let symbolId: Int
        }
        
        let category: String
        let list: [MarketSymbol]
        let nextPageCursor: String
    }
    
    struct RetExtInfo: Decodable {}
    
    let retCode: Int
    let retMsg: String
    let result: Result
    let retExtInfo: RetExtInfo
    let time: Int64
}
