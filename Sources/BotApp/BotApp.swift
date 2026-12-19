// The Swift Programming Language
// https://docs.swift.org/swift-book

import Foundation

@main
struct BotApp {

    static var strategy: IStrategy?
    static var engine: BrokerMessagesEngine?
    
    static func main() async throws {
        do {
            Self.strategy = try await StrategyA()
            Self.engine = try await BrokerMessagesEngine(delegate: strategy)
            try await engine?.start()
        } catch {
            print(">: error: \(error)")
        }
    }
}
