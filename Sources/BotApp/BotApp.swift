// The Swift Programming Language
// https://docs.swift.org/swift-book

@main
struct BotApp {
    
    private enum `Error`: Swift.Error {
        case noScale
        case noBestTicker
    }
    
    static let symbols = [/*"BTCUSDT", */"FETUSDT", "RENDERUSDT", "WLDUSDT", "NEARUSDT", "ARKMUSDT"]
    static var engine: Engine?
    
    static func main() async throws {
        do {
            let ticker = try await getBestTicker()
            let scale = try await getScale(ticker.symbol)
            let symbolLastPrice = scale.scalePrice(ticker.lastPrice)
            Self.engine = try await Engine(symbol: ticker.symbol, symbolLastPrice: symbolLastPrice, scale: scale)
            try await engine?.start()
        } catch {
            print(">: error: \(error)")
        }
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
    
    private static func getScale(_ symbol: String) async throws -> Scale {
        let market = MarketBackend()
        let exchangeInfo = try await market.fetchInstrumentsInfo(symbol)
        let symbol = exchangeInfo.result.list.first(where: { $0.symbol == symbol })
        
        return try {
            guard
                let tickSize = symbol?.priceFilter.tickSize,
                let qtyStep = symbol?.lotSizeFilter.qtyStep
            else {
                throw Error.noScale
            }
            
            func scale(from string: String) -> Int {
                guard let dotIndex = string.firstIndex(of: ".") else { return .zero }
                let fractional = string[string.index(after: dotIndex)...]
                var zeros = 0
                for ch in fractional {
                    if ch == "0" {
                        zeros += 1
                    } else {
                        break
                    }
                }
                var scale: Int = 1
                for _ in 0...zeros {
                    scale *= 10
                }
                return scale
            }
            
            return Scale(
                priceScale: scale(from: tickSize),
                qtyScale: scale(from: qtyStep)
            )
        }()
    }
}
