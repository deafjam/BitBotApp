//
//  UIEventManager.swift
//  BotApp
//
//  Created by Евгений Котовщиков on 03.08.2026.
//

import Foundation
import NIO

public actor UIEventManager {
    
    private let socketClient: SocketClient
    private let symbol: String
    
    init(socketClient: SocketClient, symbol: String) {
        self.socketClient = socketClient
        self.symbol = symbol
    }
    
    /// 1. Отправка события об ОТКРЫТИИ новой позиции для отрисовки на UI
    func notifyPositionOpened(id: String, side: Position.Side, qty: Double, entryPrice: Double, stopPrice: Double) async {
        let sideStr = side == .long ? "LONG" : "SHORT"
        
        let payload = """
        {"event":"POSITION_OPENED","data":{"id":"\(id)","symbol":"\(symbol)","side":"\(sideStr)","qty":\(qty),"entryPrice":\(entryPrice),"stopPrice":\(stopPrice)}}
        """
        
        await transmit(payload: payload)
    }
    
    /// 2. Отправка события об ИЗМЕНЕНИИ уровня стоп-лосса (Безубыток / Трейлинг)
    func notifyStopPriceChanged(id: String, reason: String, oldStop: Double, newStop: Double) async {
        let payload = """
        {"event":"STOP_CHANGED","data":{"id":"\(id)","symbol":"\(symbol)","reason":"\(reason)","oldStopPrice":\(oldStop),"newStopPrice":\(newStop)}}
        """
        
        await transmit(payload: payload)
    }
    
    /// 3. Отправка события о ЧАСТИЧНОМ закрытии позиции (Фиксация Тейк-Профита)
    func notifyPositionPartialClose(id: String, qtyClosed: Double, remainingQty: Double, price: Double) async {
        let payload = """
        {"event":"POSITION_PARTIAL_CLOSE","data":{"id":"\(id)","symbol":"\(symbol)","qtyClosed":\(qtyClosed),"remainingQty":\(remainingQty),"price":\(price)}}
        """
        
        await transmit(payload: payload)
    }
    
    /// 4. Отправка события о ПОЛНОМ закрытии позиции (Хард-стоп или полный Тейк)
    func notifyPositionClosed(id: String, reason: String, price: Double) async {
        let payload = """
        {"event":"POSITION_CLOSED","data":{"id":"\(id)","symbol":"\(symbol)","reason":"\(reason)","closePrice":\(price)}}
        """
        
        await transmit(payload: payload)
    }
    
    /// Передача пакета в сетевой поток SwiftNIO
    private func transmit(payload: String) async {
        // 1. Быстро проверяем, подключен ли UI в данный момент
        let isUIConnected = await socketClient.checkConnection()
        
        // Если никто не смотрит на график — просто выходим, экономим ресурсы
        guard isUIConnected else { return }
        
        do {
            try await socketClient.send(text: payload)
        } catch SocketClientError.channelNotAvailable {
            // Тихо игнорируем, если клиент отключился прямо в момент отправки
            return
        } catch {
            // Выводим в консоль только реальные аппаратные сбои сетевой карты
            print("🚨 [UI Network Crash] Сбой отправки фрейма: \(error.localizedDescription)")
        }
    }
}
