//
//  File.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 19.12.2026.
//

import Foundation

final actor StrategyB: IStrategy {
    
    let symbols: [String] = ["ETHUSDT", "SOLUSDT"]
    let scales: [Scale]
    
    private let broadcaster: WebSocketBroadcaster
    private var listenerTask: Task<Void, Never>?
    
    private let stringParser: StrategyBStringParser
    
    init() async throws {
        self.scales = try await symbols.asyncMap({ try await Self.getScale($0) })
        self.broadcaster = WebSocketBroadcaster(subscriptionTopics: ["orderbook.50", "kline.15"], symbols: symbols)
        self.stringParser = StrategyBStringParser(/*scale: scales*/)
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
                    break
                case let .incoming(message):
                    try? await handleIncoming(message)
                case .streamFailure:
                    break
                }
            }
        }
    }
    
    func handleIncoming(_ message: URLSessionWebSocketTask.Message) async throws {
        switch message {
        case .string(let text):
            guard let updateEvent = stringParser.parseEvent(from: text) else { return }
            switch updateEvent {
            case let .kline(update):
                print(">: \(update)")
            }
            
        case .data(let data):
            print("Получены бинарные данные: \(data.count) байт")
        @unknown default:
            break
        }
    }
}
