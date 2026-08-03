//
//  LadderSide.swift
//  OrderBookEngine
//
//  Created by Евгений Котовщиков on 23.05.2026.
//

import Foundation

@frozen
nonisolated public struct Level: Sendable {
    
    var qty: Int64 = .zero
}

final class LadderSide: @unchecked Sendable {
    
    enum Direction { case ask, bid }
    
    let basePrice: Int64
    let tickSize: Int64
    let depth: Int64
    
    let levels: UnsafeMutableBufferPointer<Level>
    
    internal var bestIndex: Int64
    internal let direction: Direction
    
    init(
        direction: Direction,
        basePrice: Int64,
        tickSize: Int64,
        depth: Int64
    ) {
        self.direction = direction
        self.basePrice = basePrice
        self.tickSize = tickSize
        self.depth = depth
        self.bestIndex = (direction == .bid) ? -1 : depth
        
        let ptr = UnsafeMutablePointer<Level>.allocate(capacity: Int(depth))
        
        ptr.initialize(repeating: Level(), count: Int(depth))
        
        self.levels = UnsafeMutableBufferPointer(start: ptr, count: Int(depth))
    }
    
    deinit {
        levels.baseAddress?.deinitialize(count: Int(depth))
        levels.baseAddress?.deallocate()
    }
    
    @inline(__always)
    func update(price: Int64, qty: Int64) {
        let index = (price - basePrice) / tickSize
        guard index >= 0 && index < depth else { return }
        
        levels[Int(index)].qty = qty
        
        if direction == .bid {
            if qty > 0 {
                if bestIndex == -1 || index > bestIndex {
                    bestIndex = index
                }
            } else if index == bestIndex {
                moveBestDown(from: index)
            }
        } else {
            if qty > 0 {
                if bestIndex == depth || index < bestIndex {
                    bestIndex = index
                }
            } else if index == bestIndex {
                moveBestUp(from: index)
            }
        }
    }
    
    @inline(__always)
    private func moveBestDown(from removedIndex: Int64) {
        var idx = removedIndex - 1
        while idx >= 0 {
            if levels[Int(idx)].qty > 0 {
                bestIndex = idx
                return
            }
            idx -= 1
        }
        bestIndex = -1
    }
    
    @inline(__always)
    private func moveBestUp(from removedIndex: Int64) {
        var idx = removedIndex + 1
        while idx < depth {
            if levels[Int(idx)].qty > 0 {
                bestIndex = idx
                return
            }
            idx += 1
        }
        bestIndex = depth
    }
    
    @inline(__always)
    func bestPrice() -> Int64? {
        if direction == .bid {
                // Проверяем, что индекс валидный (больше или равен 0)
            guard bestIndex >= 0 else { return nil }
            return basePrice + bestIndex * tickSize
        } else {
            // Проверяем, что индекс валидный (меньше, чем размер стакана)
            guard bestIndex < depth else { return nil }
            return basePrice + bestIndex * tickSize
        }
    }
    
    @inline(__always)
    func level(at index: Int) -> Level? {
        let targetIndex: Int
        if direction == .bid {
            targetIndex = Int(bestIndex) - index
        } else {
            targetIndex = Int(bestIndex) + index
        }
        
        guard targetIndex >= 0 && targetIndex < depth else { return Level(qty: 0) }
        return levels[targetIndex]
    }
    
    @inline(__always)
    func qty(at price: Int64) -> Int64 {
        let index = (price - basePrice) / tickSize
        guard index >= 0, index < depth else { return 0 }
        return levels[Int(index)].qty
    }
    
    @inline(__always)
    func clear() {
        levels.baseAddress?.initialize(repeating: Level(), count: Int(depth))
        bestIndex = direction == .bid ? -1 : depth
    }
}
