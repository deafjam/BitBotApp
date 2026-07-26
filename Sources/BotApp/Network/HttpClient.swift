//
//  HttpClient.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 27.05.2026.
//

import Foundation

final actor NetworkClient {
    
    enum NetworkError: Error {
        case invalidResponse
        case decodingError(details: String)
    }
    
    static func execute<T: Decodable>(
        _ context: (request: URLRequest, session: URLSession, decoder: JSONDecoder)
    ) async throws -> T {
        let (data, response) = try await context.session.data(for: context.request)
        
        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw NetworkError.invalidResponse
        }
        
        do {
            return try context.decoder.decode(T.self, from: data)
        } catch let decodingError as DecodingError {
            let errorDetails = parseDecodingError(decodingError)
            throw NetworkError.decodingError(details: errorDetails)
        }
    }
    
    static func execute(
        _ context: (request: URLRequest, session: URLSession, decoder: JSONDecoder)
    ) async throws {
        let (_, response) = try await context.session.data(for: context.request)
        
//        print(">: \(String(data: data, encoding: .utf8))")
        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw NetworkError.invalidResponse
        }
    }
    
    private static func parseDecodingError(_ error: DecodingError) -> String {
        switch error {
        case .typeMismatch(let type, let context):
            let path = context.codingPath.map { $0.stringValue }.joined(separator: ".")
            return "Несовпадение типов в поле [\(path)]. Ожидался тип: \(type). Описание: \(context.debugDescription)"
            
        case .valueNotFound(let type, let context):
            let path = context.codingPath.map { $0.stringValue }.joined(separator: ".")
            return "Значение null или отсутствует для типа \(type) в поле [\(path)]. Описание: \(context.debugDescription)"
            
        case .keyNotFound(let key, let context):
            let path = (context.codingPath + [key]).map { $0.stringValue }.joined(separator: ".")
            return "Ключ не найден. Отсутствует обязательное поле: [\(path)]"
            
        case .dataCorrupted(let context):
            let path = context.codingPath.map { $0.stringValue }.joined(separator: ".")
            return "JSON поврежден или имеет неверный формат. Поле: [\(path)]. Описание: \(context.debugDescription)"
            
        @unknown default:
            return "Неизвестная ошибка декодирования: \(error.localizedDescription)"
        }
    }
}
