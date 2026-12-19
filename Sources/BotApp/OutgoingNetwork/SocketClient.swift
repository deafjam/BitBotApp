//
//  SocketClient.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 03.08.2026.
//

import NIO
import NIOWebSocket
import Foundation

public actor SocketClient {
    private var channel: Channel?
    private var isConnected: Bool = false
    
    func setChannel(_ channel: Channel) {
        self.channel = channel
        self.isConnected = true
    }
    
    func disconnect() {
        self.channel = nil
        self.isConnected = false
    }
    
    func checkConnection() -> Bool {
        guard let activeChannel = channel else { return false }
        
        if activeChannel.isActive && isConnected {
            return true
        } else {
            isConnected = false
            return false
        }
    }
    
    func send(text: String) async throws {
        guard let channel = channel, channel.isActive else {
            self.isConnected = false
            throw SocketClientError.channelNotAvailable
        }
        
        var buffer = channel.allocator.buffer(capacity: text.utf8.count)
        buffer.writeString(text)
        
        let frame = WebSocketFrame(fin: true, opcode: .text, data: buffer)
        
        do {
            try await channel.writeAndFlush(frame).get()
        } catch {
            self.isConnected = false
            throw SocketClientError.transmitFailed(underlying: error)
        }
    }
}

// MARK: - Ошибки транспортного уровня
enum SocketClientError: Error, LocalizedError {
    case channelNotAvailable
    case transmitFailed(underlying: Error)
    
    var errorDescription: String? {
        switch self {
        case .channelNotAvailable:
            return "Отправка невозможна: соединение с UI приложением не установлено."
        case .transmitFailed(let error):
            return "Ошибка записи фрейма в сетевой стек SwiftNIO: \(error.localizedDescription)"
        }
    }
}
