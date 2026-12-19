//
//  SymbolOrderBook.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 13.12.2026.
//

struct SymbolOrderBook {
    
    let symbol: String
    var orderBook: OrderBook
    
    init(symbol: String, orderBook: OrderBook) {
        self.symbol = symbol
        self.orderBook = orderBook
    }
}

final actor SymbolOrderBookManager {
    
    private var symbolBooks: [String: SymbolOrderBook] = [:]
    
    func addSymbol(symbol: String) -> SymbolOrderBook {
        let orderBook = OrderBook()
        let symbolBook = SymbolOrderBook(symbol: symbol, orderBook: orderBook)
        symbolBooks[symbol] = symbolBook
        return symbolBook
    }
    
    func getSymbolBook(symbol: String) -> SymbolOrderBook? {
        symbolBooks[symbol]
    }
    
    func removeSymbol(symbol: String) {
        symbolBooks.removeValue(forKey: symbol)
    }
}
