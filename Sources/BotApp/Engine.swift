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
            spoofingDetector: SpoofingDetector(tradeBuffer: tradeBuffer)
        )
        self.stringParser = ByBitStringParser(scale: scale)
        self.positionManager = try await PositionManager(symbol: symbol, scale: scale)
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
                    "publicTrade.\(symbol)"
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
        for try await message in socketStream {
            switch message {
            case .string(let text):
//                if !text.contains("orderbook") && !text.contains("publicTrade") {
//                    print(">: text: \(text)")
//                }
                guard let updateEvent = stringParser?.parseEvent(from: text) else { continue }
                switch updateEvent {
                case let .depth(update):
                    await signalEngine.update(update)
                    await orderBookSynchronizer.onWebSocketEvent(
                        event: DepthEvent(
                            isSnapshot: update.isSnapshot,
                            updateId: update.id,
                            sequence: update.sequence,
                            bids: update.bids,
                            asks: update.asks
                        )
                    )
                    await getSignal(update)
                case let .trade(update):
                    await tradeBuffer.append(update)
                    await signalEngine.update(update)
                case let .execution(update):
                    print(">: execution: \(update)")
                case let .position(update):
                    print(">: position: \(update)")
                    await self.positionManager?.update(update)
                }
                
            case .data(let data):
                print("Получены бинарные данные: \(data.count) байт")
            @unknown default:
                break
            }
        }
    }
}

extension Engine {
    
    func getSignal(_ update: OrderBookUpdate) async {
        /// isSnapshot
        Task.detached(name: "signal.task", priority: .high) {
            let signal = await self.signalEngine.calculate(now: update.timestamp)
            _ = await self.positionManager?.update(
                signal: signal,
                timestamp: update.timestamp,
                bestBid: self.orderBookSynchronizer.orderBook.lastBestBid,
                bestAsk: self.orderBookSynchronizer.orderBook.lastBestAsk
            )
        }
    }
}
