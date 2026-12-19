//
//  Model.swift
//  Engine
//
//  Created by Евгений Котовщиков on 14.05.2026.
//

import Foundation

protocol EngineMessageDelegate: AnyObject, Sendable {
    
    var symbols: [String] { get }
    
    func handleIncoming(_ message: URLSessionWebSocketTask.Message) async throws
    func handleStreamFailure() async
    func handleStart() async throws
}

final actor BrokerMessagesEngine {
    
    private enum `Error`: Swift.Error {
        case noWebSocketUrl
    }
    
    private var streams: [SocketStream] = []

    private var lastEventTimestamps: Date?
    
    init(delegate: EngineMessageDelegate?) async throws {
        self.delegate = delegate
    }
    
    private weak var delegate: EngineMessageDelegate?
    
    public func start() async throws {
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask { [weak self] in
                guard
                    let args = await self?.delegate?.symbols.flatMap({ ["orderbook.50.\($0)", "publicTrade.\($0)", "kline.1.\($0)"]})
                else {
                    return
                }
                
                try await self?.connect(
                    to: "\(RequestBuilder.api.endpoint.ws)",
                    subscribe: SubscribeRequest(op: "subscribe", args: args)
                )
            }
            group.addTask { [weak self] in
                guard let self else { return }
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
            group.addTask { [weak self] in
                guard let self else { return }
                try await delegate?.handleStart()
            }
            try await group.waitForAll()
        }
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
        startTimeoutChecker(timeoutInterval: 3.0)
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
                let lastEvent = await lastEventTimestamps ?? Date()
                let timeSinceLastEvent = Date().timeIntervalSince(lastEvent)
                
                if timeSinceLastEvent >= timeoutInterval {
                    print(">: ⚠️ ВНИМАНИЕ! Сокет не шлет события уже \(String(format: "%.2f", timeSinceLastEvent)) сек. Перезапуск...")
                    await handleStreamFailure()
                    break
                }
            }
        }
    }
    
    private func handleStreamFailure() async {
        print(">: Инициирован аварийный перезапуск сети...")
        await disconnect()
        await delegate?.handleStreamFailure()
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        try? await start()
    }
    
    private func handleIncomingMessage(_ message: URLSessionWebSocketTask.Message) async throws {
        try await delegate?.handleIncoming(message)
    }
}
