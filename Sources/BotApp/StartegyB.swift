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
    
    init() async throws {
        self.scales = try await symbols.asyncMap({ try await Self.getScale($0) })
        self.broadcaster = WebSocketBroadcaster(subscriptionTopics: ["orderbook.50", "kline.15"], symbols: symbols)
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
                print(">: event: \(event)")
            }
        }
    }
}
