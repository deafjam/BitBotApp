//
//  extension.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 19.12.2026.
//

import Foundation

public extension Sequence {

    func asyncForEach(_ operation: @Sendable (Element) async throws -> Void) async rethrows {
        for element in self {
            try await operation(element)
        }
    }

    func asyncFilter(_ filter: (Element) async -> Bool) async -> [Element] {
        var values = [Element]()
        for element in self where await filter(element) {
            values.append(element)
        }
        return values
    }

    func asyncMap<T>(
        @_inheritActorContext _ transform: @Sendable (Element) async throws -> T
    ) async rethrows -> [T] {
        var values = [T]()
        for element in self {
            try await values.append(transform(element))
        }
        return values
    }
    
    func asyncCompactMap<T>(
            @_inheritActorContext _ transform: @Sendable (Element) async throws -> T?
        ) async rethrows -> [T] {
            var values = [T]()
            for element in self {
                if let value = try await transform(element) {
                    values.append(value)
                }
            }
            return values
        }
        
        func asyncFlatMap<SegmentOfResult: Sequence>(
            @_inheritActorContext _ transform: @Sendable (Element) async throws -> SegmentOfResult
        ) async rethrows -> [SegmentOfResult.Element] {
            var values = [SegmentOfResult.Element]()
            for element in self {
                try await values.append(contentsOf: transform(element))
            }
            return values
        }
}
