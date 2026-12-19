//
//  UIWebSocketHandler.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 03.08.2026.
//

import NIO
import NIOWebSocket

final class UIWebSocketHandler: ChannelInboundHandler {
    typealias InboundIn = WebSocketFrame
    typealias OutboundOut = WebSocketFrame
    
    private let socketClient: SocketClient
    
    init(socketClient: SocketClient) {
        self.socketClient = socketClient
    }
    
    func handlerAdded(context: ChannelHandlerContext) {
        let channel = context.channel
        Task {
            await socketClient.setChannel(channel)
        }
    }
    
    // Метод оставляем как бэкап, но основную логику теперь забирает handlerAdded
    func channelActive(context: ChannelHandlerContext) {
        context.fireChannelActive()
    }
    
    // Вызывается при отключении UI
    func channelInactive(context: ChannelHandlerContext) {
        Task {
            await socketClient.disconnect()
        }
        context.fireChannelInactive()
    }
    
    // Чтение входящих фреймов от UI
    func channelRead(context: ChannelHandlerContext, data: NIOAny) {
        let frame = self.unwrapInboundIn(data)
        
        switch frame.opcode {
        case .pong:
            // UI ответил на наш Ping. Соединение в порядке, ничего делать не нужно.
            break
        case .text:
            // Обработка входящих текстовых команд от UI (если есть)
            context.fireChannelRead(data)
        case .connectionClose:
            // UI инициировал закрытие
            context.close(promise: nil)
        default:
            break
        }
    }
    
    // Вызывается автоматически через EventLoop, когда IdleStateHandler фиксирует 5 секунд тишины
    func userInboundEventTriggered(context: ChannelHandlerContext, event: Any) {
        if let idleStateEvent = event as? IdleStateHandler.IdleStateEvent, idleStateEvent == .write {
            
            // Если движок ничего не писал в UI 5 секунд, генерируем Ping фрейм
            let pingFrame = WebSocketFrame(fin: true, opcode: .ping, data: context.channel.allocator.buffer(capacity: 0))
            
            // Записываем напрямую в сеть, минуя общую очередь Swift Concurrency
            context.writeAndFlush(self.wrapOutboundOut(pingFrame), promise: nil)
        } else {
            context.fireUserInboundEventTriggered(event)
        }
    }
}
