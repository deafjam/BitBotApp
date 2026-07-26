//
//  SocketStream.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 23.05.2026.
//

import Foundation

typealias WebSocketStream = AsyncThrowingStream<URLSessionWebSocketTask.Message, Error>

struct SocketStream: AsyncSequence, Sendable {
    
    typealias AsyncIterator = AsyncThrowingStream<URLSessionWebSocketTask.Message, Error>.Iterator
    typealias Element = URLSessionWebSocketTask.Message

    private final class ContinuationBox: @unchecked Sendable {
        var continuation: AsyncThrowingStream<URLSessionWebSocketTask.Message, Error>.Continuation?
    }

    private let box = ContinuationBox()
    private let task: URLSessionWebSocketTask
    
    private let stream: AsyncThrowingStream<URLSessionWebSocketTask.Message, Error>

    init(task: URLSessionWebSocketTask) {
        self.task = task
        
        let taskRef = task
        let boxRef = self.box
        
        self.stream = AsyncThrowingStream { continuation in
            boxRef.continuation = continuation
            
            Task.detached {
                while taskRef.closeCode == .invalid {
                    do {
                        let value = try await taskRef.receive()
                        continuation.yield(value)
                    } catch {
                        continuation.finish(throwing: error)
                        break
                    }
                }
            }
        }
        
        task.resume()
    }
    
    func send<T: Encodable>(_ value: T) async throws {
        let data = try JSONEncoder().encode(value)
        let json = String(decoding: data, as: UTF8.self)
        try await task.send(.string(json))
    }

    func makeAsyncIterator() -> AsyncIterator {
        return stream.makeAsyncIterator()
    }

    func cancel() {
        task.cancel(with: .goingAway, reason: nil)
        box.continuation?.finish()
    }
}
