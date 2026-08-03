//
//  PositionStore.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 31.07.2026.
//

actor PositionStore {
    
    private var currentPosition: Position?
    
    func getPosition() -> Position? {
        return currentPosition
    }
    
    func updatePosition(_ newPosition: Position?) {
        self.currentPosition = newPosition
    }
}
