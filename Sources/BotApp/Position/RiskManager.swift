//
//  RiskManager.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 04.07.2026.
//

import Foundation

final actor RiskManager {
    
    enum FeeType {
        case maker // maker для лимитных ордеров
        case taker // taker для рыночные ордера
    }
    
    enum FeeError: Error {
        case feeNotFound
    }
    
    private(set) var accountBalance: Double
    private let riskPercent: Double = 0.01 // 0.03 - 3%
    private let symbol: String
    private let leverage: Double = 10
    private let safetyFactor = 0.97
    public let fee: Double
    private let qtyStep: Double
    
    init(
        symbol: String,
        accountBalance: Double = 303.27,
        feeType: FeeType = .maker
    ) async throws {
        self.symbol = symbol
//        let accountBalance = try await AccountBackend()
//            .fetchAvailableBalance(coin: "USDT")
//            .result
//            .list
//            .first?
//            .totalAvailableBalanceValue ?? 0.0
        self.accountBalance = accountBalance
        self.fee = try await {
            guard let symbolInfo = try await AccountBackend().fetchFeeRate(symbol: symbol)
                .result
                .list
                .first(where: { $0.symbol == symbol })
            else {
                throw FeeError.feeNotFound
            }
            
            switch feeType {
            case .maker: return symbolInfo.makerValue
            case .taker: return symbolInfo.takerValue
            }
        }()
//        self.fee = 0.0002
           
        self.qtyStep = try await MarketBackend().fetchInstrumentsInfo(symbol)
            .result
            .list
            .first(where: { $0.symbol == symbol })?
            .lotSizeFilter
            .qtyStepValue ?? 0.001
        print("Starting ... \(symbol), riskPercent: \(riskPercent * 100), accountBalance: \(accountBalance), fee: \(self.fee)")
    }
    
    func apply(pnl: Double) {
        accountBalance += pnl
    }
    
    func positionSize(
        entry: Double,
        stop: Double
    ) -> Double {
        let stopDistance = abs(entry - stop)
        guard stopDistance > 0 else { return 0 }

        // Максимальный убыток по сделке
        let riskMoney = accountBalance * riskPercent

        // Комиссия на одну монету
        let entryFee = entry * fee
        let exitFee  = stop * fee

        // Общий риск на одну монету
        let riskPerCoin = stopDistance + entryFee + exitFee

        // Размер позиции исходя из риска
        var riskQty = riskMoney / riskPerCoin

        // Ограничение по доступной марже
        let maxQtyByMargin = (accountBalance * leverage * safetyFactor) / (entry * (1 + fee))

        riskQty = min(riskQty, maxQtyByMargin)
        
        let precision = 1.0 / qtyStep
        let roundedQty = floor(riskQty * precision) / precision

        return max(roundedQty, 0)
    }
    
    func unreleasedPnl(
        _ position: Position,
        price: Double
    ) -> (Double, Double) {
        let diff = position.side == .long
                ? price - position.entryPrice
                : position.entryPrice - price
        
        let grossPnl = diff * position.qty
        let openFee = position.entryPrice * position.qty * fee
        let closeFee = price * position.qty * fee
        let netPnl = grossPnl - openFee - closeFee

        return (diff, netPnl)
    }
}
