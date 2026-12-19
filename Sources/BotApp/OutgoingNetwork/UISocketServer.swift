//
//  UISocketServer.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 03.08.2026.
//


@preconcurrency import NIO
@preconcurrency import NIOHTTP1
@preconcurrency import NIOWebSocket
import Foundation

public final class UISocketServer {
    
    private let host: String
    private let port: Int
    private let socketClient: SocketClient
    
    private var group: EventLoopGroup?
    private var serverChannel: Channel?
    
    public init(host: String = "127.0.0.1", port: Int = 8080, socketClient: SocketClient) {
        self.host = host
        self.port = port
        self.socketClient = socketClient
    }
    
    /// Запуск сервера
    public func start() throws {
        // Инициализируем многопоточный пул (в macOS использует Kqueue под капотом)
        let group = MultiThreadedEventLoopGroup(numberOfThreads: 1)
        self.group = group
        
        let bootstrap = ServerBootstrap(group: group)
            // Настраиваем параметры серверного сокета на уровне ОС
            .serverChannelOption(ChannelOptions.backlog, value: 256)
            .serverChannelOption(ChannelOptions.socketOption(.so_reuseaddr), value: 1)
            
            // Настраиваем конвейер для каждого входящего подключения от UI
            .childChannelInitializer { [weak self] channel in
                guard let self else { return channel.eventLoop.makeFailedFuture(ChannelError.alreadyClosed) }
                // Используем наш метод конфигурации веб-сокет пайплайна
                return configureWebSocketPipeline(channel: channel, socketClient: self.socketClient)
            }
            
            // Настраиваем параметры клиентского сокета
            .childChannelOption(ChannelOptions.socketOption(.so_reuseaddr), value: 1)
            .childChannelOption(ChannelOptions.socketOption(.tcp_nodelay), value: 1) // Отключаем алгоритм Нагла для HFT
        
        do {
            // Биндим порт и запускаем прослушивание
            let channel = try bootstrap.bind(host: self.host, port: self.port).wait()
            self.serverChannel = channel
            print("🌐 [UI Server] Сервер успешно запущен на ws://\(self.host):\(self.port)")
        } catch {
            self.shutdown()
            throw error
        }
    }
    
    public func configureWebSocketPipeline(channel: Channel, socketClient: SocketClient) -> EventLoopFuture<Void> {
        
        // 1. Создаем апгрейдер, который переведет обычное HTTP-подключение в формат WebSocket
        let webSocketUpgrader = NIOWebSocketServerUpgrader(
            shouldUpgrade: { channel, _ in
                // Разрешаем подключение любому UI (в HFT здесь можно проверять токены авторизации)
                return channel.eventLoop.makeSucceededFuture([:])
            },
            upgradePipelineHandler: { channel, _ in
                // 2. Настраиваем таймер контроля простоя:
                // Если движок ничего не писал в UI в течение 5 секунд, сгенерируется событие простоя (.write)
//                nonisolated(unsafe) let idleHandler = IdleStateHandler(writeTimeout: TimeAmount.seconds(5))
                
                // 3. Создаем ваш UIWebSocketHandler, который мы доработали до идеала
                let webSocketHandler = UIWebSocketHandler(socketClient: socketClient)
                
                // Добавляем хэндлеры в конец конвейера канала
                return channel.pipeline.addHandlers([/*idleHandler, */webSocketHandler])
            }
        )
        
        // 2. Формируем нативную конфигурацию кортежа SwiftNIO для HTTP-апгрейда
        let upgradeConfiguration: NIOHTTPServerUpgradeConfiguration = (
            upgraders: [webSocketUpgrader],
            completionHandler: { context in
                print("🚀 [UI Pipeline] HTTP-соединение успешно апгрейднуто до WebSocket протокола.")
            }
        )
        
        // 3. Встраиваем HTTP-сервер и конфигурацию апгрейда в Pipeline канала
        return channel.pipeline.configureHTTPServerPipeline(
            withPipeliningAssistance: false, // Отключаем для снижения Latency в HFT
            withServerUpgrade: upgradeConfiguration,
            withErrorHandling: true
        )
    }
    
    /// Аварийная или плановая остановка сервера
    public func shutdown() {
        print("🔌 [UI Server] Остановка сервера сокетов...")
        
        // Закрываем слушающий канал сокета
        if let serverChannel = serverChannel {
            try? serverChannel.close().wait()
            self.serverChannel = nil
        }
        
        // Освобождаем пул потоков
        if let group = group {
            try? group.syncShutdownGracefully()
            self.group = nil
        }
        print("🛑 [UI Server] Сервер полностью остановлен.")
    }
}
