// The Swift Programming Language
// https://docs.swift.org/swift-book

import Foundation

@main
struct BotApp {

    static var strategy: IStrategy?
    
    static func main() async throws {
        do {
            Self.strategy = try await StrategyA()
        } catch {
            print(">: error: \(error)")
        }
    }
}
