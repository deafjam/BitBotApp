//
//  RequestBuilder.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 14.07.2026.
//

import Foundation
import CryptoKit

final actor RequestBuilder {
    
    enum NetworkError: Error {
        case invalidURL
    }
    
    enum RequestType: String, Sendable {
        case get = "GET"
        case post = "POST"
        case put = "PUT"
        case delete = "DELETE"
        case patch = "PATCH"
    }
    
    let session: URLSession
    let decoder: JSONDecoder
    private let host: String
    
    private var method: RequestType = .get
    private var path: String = ""
    private var queryItems: [URLQueryItem] = []
    private var headers: [String: String] = [:]
    private var body: Data? = nil
    
    static let api = ByBitMarketType.mainnet
    
    init(host: String = api.endpoint.rest, session: URLSession = .shared, decoder: JSONDecoder = JSONDecoder()) {
        self.host = host
        self.session = session
        self.decoder = decoder
    }
    
    func setMethod(_ method: RequestType) -> Self {
        self.method = method
        return self
    }
    
    func setPath(_ path: String) -> Self {
        self.path = path
        return self
    }
    
    func addQueryItem(name: String, value: String?) -> Self {
        self.queryItems.append(URLQueryItem(name: name, value: value))
        return self
    }
    
    func addQueryItems(_ items: [URLQueryItem]) -> Self {
        self.queryItems.append(contentsOf: items)
        return self
    }
    
    func addHeader(key: String, value: String) -> Self {
        self.headers[key] = value
        return self
    }
    
    func addHeaders(_ headers: [String: String]) -> Self {
        headers.forEach { self.headers[$0.key] = $0.value }
        return self
    }
    
    func setBody<E: Encodable>(_ bodyObject: E, encoder: JSONEncoder = JSONEncoder()) -> Self {
        self.body = try? encoder.encode(bodyObject)
        // Автоматически добавляем заголовок контента, если есть body
        if self.headers["Content-Type"] == nil {
            self.headers["Content-Type"] = "application/json"
        }
        return self
    }
    
    func setRawBody(_ data: Data) -> Self {
        self.body = data 
        if self.headers["Content-Type"] == nil {
            self.headers["Content-Type"] = "application/json"
        }
        return self
    }
    
    func addSignaturedHeaders(_ queryItems: [URLQueryItem]) -> Self {
        let queryString = queryItems.compactMap { item in
            guard let value = item.value?.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { return nil }
            return "\(item.name)=\(value)"
        }.joined(separator: "&")
        let timestamp = String(Int64(Date().timeIntervalSince1970 * 1000))
        let apiKey = RequestBuilder.api.keys.apiKey
        let recvWindow = "5000"
        let signaturePayload = timestamp + apiKey + recvWindow + queryString
        
        let signature = Self.sign(query: signaturePayload, secret: RequestBuilder.api.keys.secretKey)
        
        return addHeaders([
            "X-BAPI-API-KEY": apiKey,
            "X-BAPI-TIMESTAMP": timestamp,
            "X-BAPI-RECV-WINDOW": recvWindow,
            "X-BAPI-SIGN": signature
        ])
    }
    
    func addSignaturedBody(jsonBody: String) -> Self {
        let timestamp = String(Int64(Date().timeIntervalSince1970 * 1000))
        let apiKey = RequestBuilder.api.keys.apiKey
        let recvWindow = "5000"
        let signaturePayload = timestamp + apiKey + recvWindow + jsonBody
        
        let signature = Self.sign(query: signaturePayload, secret: RequestBuilder.api.keys.secretKey)
        
        return addHeaders([
            "X-BAPI-API-KEY": apiKey,
            "X-BAPI-TIMESTAMP": timestamp,
            "X-BAPI-RECV-WINDOW": recvWindow,
            "X-BAPI-SIGN": signature
        ])
    }
    
    static func sign(
        query: String,
        secret: String
    ) -> String {
        let key = SymmetricKey(data: Data(secret.utf8))
        let signature = HMAC<SHA256>.authenticationCode(for: Data(query.utf8), using: key)
        return signature.map { String(format: "%02hhx", $0)}.joined()
    }
    
    // Финальная сборка URLRequest
    func build() throws -> (URLRequest, URLSession, JSONDecoder) {
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        components.path = path
        if !queryItems.isEmpty {
            components.queryItems = queryItems
        }
        
        guard let url = components.url else {
            throw NetworkError.invalidURL
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = method.rawValue
        request.httpBody = body
        
        headers.forEach { key, value in
            request.setValue(value, forHTTPHeaderField: key)
        }
        
        return (request, session, decoder)
    }
}


