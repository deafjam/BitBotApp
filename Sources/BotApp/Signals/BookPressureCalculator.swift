//
//  BookPressureCalculator.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 30.07.2026.
//

import Foundation

public actor BookPressureCalculator {

    public struct Snapshot {
        let timestamp: Int64
        let bidVolume: Double
        let askVolume: Double
    }

    private var history: [Snapshot] = []

    public func update(
        timestamp: Int64,
        bidVolume: Double,
        askVolume: Double
    ) {

        history.append(
            Snapshot(
                timestamp: timestamp,
                bidVolume: bidVolume,
                askVolume: askVolume
            )
        )

        while let first = history.first,
              timestamp - first.timestamp > 5000 {
            history.removeFirst()
        }
    }

    public func pressure(last milliseconds: Int64, now: Int64) -> Double {

        guard
            let current = history.last,
            let old = history.last(where: {
                now - $0.timestamp >= milliseconds
            })
        else {
            return 0
        }

        let bidDelta = current.bidVolume - old.bidVolume
        let askDelta = current.askVolume - old.askVolume

        let raw = bidDelta - askDelta

        return tanh(raw / 3000.0)
    }
}
