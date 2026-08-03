//
//  Model.swift
//  Engine
//
//  Created by Евгений Котовщиков on 14.05.2026.
//

import Foundation

final actor Engine {
    
    private enum `Error`: Swift.Error {
        case noWebSocketUrl
    }
    
    private var streams: [SocketStream] = []
    private let symbol: String
    private let scale: Scale
    private let stringParser: ByBitStringParser?
    private let orderBookSynchronizer: DepthSynchronizer
    private let signalEngine: SignalEngine
    private let tradeBuffer = TradeBuffer()
    private let positionManager: PositionManager?
    private var lastEventTimestamps: Date?
    private let atrCalculator = ATRCalculator(period: 14)
    private let bookPressure = BookPressureCalculator()
    
    init(
        symbol: String,
        scale: Scale
    ) async throws {
        self.symbol = symbol
        self.scale = scale
        self.orderBookSynchronizer = DepthSynchronizer()
        self.signalEngine = SignalEngine(
            orderBook: orderBookSynchronizer.orderBook,
            deltaTrades: DeltaTrades(),
            ofiCalculator: OFICalculator(orderBook: orderBookSynchronizer.orderBook),
            spoofingDetector: SpoofingDetector(tradeBuffer: tradeBuffer),
            bookPressure: bookPressure
        )
        self.stringParser = ByBitStringParser(scale: scale)
        self.positionManager = try await PositionManager(symbol: symbol, scale: scale)
        try await self.atrCalculator.fetchHistoryAndWarmUp(symbol: symbol)
    }
    
    public var orderBook: OrderBook {
        orderBookSynchronizer.orderBook
    }
    
    public func start() async throws {
        try await connect(
            to: "\(RequestBuilder.api.endpoint.ws)",
            subscribe: SubscribeRequest(
                op: "subscribe",
                args: [
                    "orderbook.50.\(symbol)",
                    "publicTrade.\(symbol)",
                    "kline.1.\(symbol)"
                ]
            )
        )
        try await connect(
            to: "\(RequestBuilder.api.endpoint.privateWs)",
            withAuth: true,
            subscribe: SubscribeRequest(
                op: "subscribe",
                args: [
                    "position",
                    "execution",
                    "order",
                    "wallet"
                ]
            )
        )
    }
    
    func connect(to url: String, withAuth: Bool = false, subscribe: SubscribeRequest) async throws {
        guard let connectionUrl = URL(string: url) else { throw Error.noWebSocketUrl }
        let session = URLSession(configuration: .default, delegate: nil, delegateQueue: nil)
        let task = session.webSocketTask(with: connectionUrl)
        let stream = SocketStream(task: task)
        if withAuth {
            let timestamp = Int64(Date().timeIntervalSince1970 * 1000) + 5000
            let auth = SubscribeRequest(
                op: "auth",
                args: [
                    RequestBuilder.api.keys.apiKey,
                    "\(timestamp)",
                    RequestBuilder.sign(query: "GET/realtime\(timestamp)", secret: RequestBuilder.api.keys.secretKey)
                ]
            )
            try await stream.send(auth)
        }
        try await stream.send(subscribe)
        try await listen(stream)
        streams.append(stream)
    }
    
    func disconnect() async {
        for stream in streams {
            stream.cancel()
        }
    }
    
    private func listen(_ socketStream: SocketStream) async throws {
//        startTimeoutChecker(timeoutInterval: 3.0)
        do {
            for try await message in socketStream {
                lastEventTimestamps = Date()
                try await handleIncomingMessage(message)
            }
        } catch {
            print(">: Ошибка стрима: \(error)")
            await handleStreamFailure()
        }
    }
    
    private func startTimeoutChecker(timeoutInterval: TimeInterval) {
        lastEventTimestamps = Date()
        
        Task { [weak self] in
            while true {
                try? await Task.sleep(nanoseconds: UInt64(timeoutInterval * 1_000_000_000))
                guard let self else { break }
                let lastEvent = await getLastEventTimestamp()
                let timeSinceLastEvent = Date().timeIntervalSince(lastEvent)
                
                if timeSinceLastEvent >= timeoutInterval {
                    print(">: ⚠️ ВНИМАНИЕ! Сокет не шлет события уже \(String(format: "%.2f", timeSinceLastEvent)) сек. Перезапуск...")
                    await handleStreamFailure()
                    break
                }
            }
        }
    }
    
    private func getLastEventTimestamp() -> Date {
        return lastEventTimestamps ?? Date()
    }
    
    private func handleStreamFailure() async {
        print(">: Инициирован аварийный перезапуск сети...")
        await disconnect()
        await orderBookSynchronizer.orderBook.clear()
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        try? await start()
    }
    
    private func handleIncomingMessage(_ message: URLSessionWebSocketTask.Message) async throws {
        switch message {
        case .string(let text):
//                if !text.contains("orderbook") && !text.contains("publicTrade") {
//                    print(">: text: \(text)")
//                }
            guard let updateEvent = stringParser?.parseEvent(from: text) else { return }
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
                }
            }
            
        case .data(let data):
            print("Получены бинарные данные: \(data.count) байт")
        @unknown default:
            break
        }
    }
}

extension Engine {
    
    func getSignal(_ update: OrderBookUpdate) async {
        let signal = await self.signalEngine.calculate(now: update.timestamp)
        _ = await self.positionManager?.update(
            signal: signal,
            timestamp: update.timestamp,
            bestBid: self.orderBookSynchronizer.orderBook.lastBestBid,
            bestAsk: self.orderBookSynchronizer.orderBook.lastBestAsk
        )
    }
}
