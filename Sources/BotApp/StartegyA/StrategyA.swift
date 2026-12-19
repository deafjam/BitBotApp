//
//  StrategyA.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 03.12.2026.
//

import Foundation

fileprivate enum `Error`: Swift.Error {
    case noScale
    case noBestTicker
}

protocol IStrategy { }

extension IStrategy {
    
    static func getScale(_ symbol: String) async throws -> Scale {
        let exchangeInfo = try await MarketBackend().fetchInstrumentsInfo(symbol)
        let symbolInfo = exchangeInfo.result.list.first(where: { $0.symbol == symbol })
        
        return try {
            guard let symbolInfo else { throw Error.noScale }
            
            func scale(from string: String) -> Int {
                guard let dotIndex = string.firstIndex(of: ".") else { return 1 }
                let fractionalPart = string[string.index(after: dotIndex)...]
                let decimalsCount = fractionalPart.count
                guard decimalsCount > 0 else { return 1 }
                return Int(pow(10.0, Double(decimalsCount)))
            }
            
            let priceScale = scale(from: symbolInfo.priceFilter.tickSize)
            let qtyScale = scale(from: symbolInfo.lotSizeFilter.qtyStep)
            
            guard priceScale > 0, qtyScale > 0 else { throw Error.noScale }
            
            return Scale(symbol: symbol, priceScale: priceScale, qtyScale: qtyScale)
        }()
    }
}

final actor StrategyA: IStrategy {
    
    private static let symbols = ["BTCUSDT", "FETUSDT", "RENDERUSDT", "WLDUSDT", "NEARUSDT", "ARKMUSDT", "SOLUSDT", "XRPUSDT", "DOGEUSDT", "PEPEUSDT"]
    
    internal let scale: Scale
    internal let symbols: [String]
    private let signalEngine: SignalEngine
    private let stringParser: ByBitStringParser
    private let orderBookSynchronizer: DepthSynchronizer
    private let tradeBuffer = TradeBuffer()
    private let positionManager: PositionManager?
    private let atrCalculator = ATRCalculator(period: 14)
    private let trendCalculator = TrendCalculator()
    private let bookPressure = BookPressureCalculator()
    private let uiServer: UISocketServer
    private let broadcaster: WebSocketBroadcaster
    
    private var listenerTask: Task<Void, Never>?
    
    init() async throws {
        let symbol = try await Self.getBestTicker().symbol
        self.symbols = [symbol]
        self.scale = try await Self.getScale(symbol)
        self.broadcaster = WebSocketBroadcaster(subscriptionTopics: ["orderbook.50", "publicTrade", "kline.1"], symbols: symbols)
        self.orderBookSynchronizer = DepthSynchronizer()
        self.signalEngine = SignalEngine(
            orderBook: orderBookSynchronizer.orderBook,
            deltaTrades: DeltaTrades(scale: scale),
            ofiCalculator: OFICalculator(orderBook: orderBookSynchronizer.orderBook, scale: scale),
            spoofingDetector: SpoofingDetector(tradeBuffer: tradeBuffer),
            bookPressure: bookPressure
        )
        self.stringParser = ByBitStringParser(scale: scale)
        
        let socketClient = SocketClient()
        let eventManager = UIEventManager(socketClient: socketClient, symbol: symbol)

        self.uiServer = UISocketServer(host: "127.0.0.1", port: 8080, socketClient: socketClient)
        try await self.atrCalculator.fetchHistoryAndWarmUp(symbol: symbol)
        try await self.trendCalculator.fetchHistoryAndWarmUp(symbol: symbol)
        self.positionManager = try await PositionManager(symbol: symbol, scale: scale, eventManager: eventManager)
        startListening()
        try await broadcaster.start()
    }
    
    deinit {
        listenerTask?.cancel()
    }
    
    private func startListening() {
        listenerTask = Task { [weak self] in
            guard let broadcaster = self?.broadcaster else { return }
            
            for await event in await broadcaster.events() {
                guard let self else { break }
                switch event {
                case .idle:
                    try? await handleStart()
                case let .incoming(message):
                    try? await handleIncoming(message)
                case .streamFailure:
                    await handleStreamFailure()
                }
            }
        }
    }
    
    func getSignal(_ update: OrderBookUpdate) async {
        let signal = await self.signalEngine.calculate(now: update.timestamp)
        _ = await self.positionManager?.update(
            signal: signal,
            timestamp: update.timestamp,
            bestBid: self.orderBookSynchronizer.orderBook.lastBestBid,
            bestAsk: self.orderBookSynchronizer.orderBook.lastBestAsk
        )
    }
    
    func handleIncoming(_ message: URLSessionWebSocketTask.Message) async throws {
        switch message {
        case .string(let text):
//                if !text.contains("orderbook") && !text.contains("publicTrade") {
//                    print(">: text: \(text)")
//                }
            guard let updateEvent = stringParser.parseEvent(from: text) else { return }
            switch updateEvent {
            case let .depth(update):
                await signalEngine.update(update)
                await orderBookSynchronizer.onWebSocketEvent(
                    DepthEvent(
                        isSnapshot: update.isSnapshot,
                        updateId: update.id,
                        sequence: update.sequence,
                        bids: update.bids,
                        asks: update.asks
                    )
                )
                let volume = await orderBookSynchronizer.orderBook.weightedBookVolume(levels: 5)
                await bookPressure.update(timestamp: update.timestamp, bidVolume: volume.bid, askVolume: volume.ask)
                await getSignal(update)
            case let .trade(update):
                await tradeBuffer.append(update)
                await signalEngine.update(update)
            case let .execution(update):
                print(">: execution: \(update)")
            case let .position(update):
                print(">: position: \(update)")
                await self.positionManager?.update(update)
            case let .kline(update):
                if update.confirm {
                    let currentATR = await atrCalculator.update(high: update.high, low: update.low, close: update.close)
                    await self.signalEngine.update(currentATR)
                    let currentTrend = await trendCalculator.update(currentPrice: update.close)
                    await self.signalEngine.update(currentTrend)
                }
            }
            
        case .data(let data):
            print("Получены бинарные данные: \(data.count) байт")
        @unknown default:
            break
        }
    }
    
    private func handleStreamFailure() async {
        await orderBookSynchronizer.orderBook.clear()
    }
    
    private func handleStart() async throws {
        try uiServer.start()
    }
    
    
    private static func getBestTicker() async throws -> Tickers.Result.Ticker {
        guard
            let bestTicker = try await TickersBackend().fetchTickersInfo()
            .result
            .list
            .filter({ symbols.contains($0.symbol) })
            .max(by: { $0.turnover24hValue < $1.turnover24hValue })
        else {
            throw Error.noBestTicker
        }
        
        return bestTicker
    }
}
