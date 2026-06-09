import Combine
import CoreBluetooth
import Foundation
import WalkingPadKit

@MainActor
final class WalkingPadController: NSObject, ObservableObject, BeltStatusStream {
    static let writeUUID = CBUUID(string: "0000fe02-0000-1000-8000-00805f9b34fb")
    static let notifyUUID = CBUUID(string: "0000fe01-0000-1000-8000-00805f9b34fb")

    @Published private(set) var latest: BeltStatus?
    @Published private(set) var isConnected = false

    // BeltStatusStream — nonisolated so it satisfies the Sendable protocol requirement.
    nonisolated let statuses: AsyncStream<BeltStatus>
    private let statusContinuation: AsyncStream<BeltStatus>.Continuation

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var writeChar: CBCharacteristic?
    private var queuedWrites: [Data] = []
    private var lastRecordContinuation: CheckedContinuation<BeltStatus?, Never>?
    private var pollTask: Task<Void, Never>?
    private var lastStatusAt: Date?
    private static let staleAfter: TimeInterval = 3

    override init() {
        (statuses, statusContinuation) = AsyncStream<BeltStatus>.makeStream()
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    /// Reliable command write: queued and flushed as the peripheral allows, so a
    /// control command is never silently dropped (writes-without-response are
    /// discarded when `canSendWriteWithoutResponse` is false).
    func send(_ command: Command) {
        queuedWrites.append(Data(command.bytes))
        flushWrites()
    }

    private func flushWrites() {
        guard let peripheral, let writeChar else { return }
        while !queuedWrites.isEmpty, peripheral.canSendWriteWithoutResponse {
            peripheral.writeValue(
                queuedWrites.removeFirst(), for: writeChar, type: .withoutResponse)
        }
    }

    func start() { send(.start) }
    func stop() { send(.stop) }
    func setSpeed(kmh: Double) { send(.setSpeed(kmh: kmh)) }
    func setMode(_ mode: BeltMode) { send(.setMode(mode)) }

    /// Best-effort status poll — if the queue is busy, skip it; the next poll covers it.
    func requestStatus() {
        guard let peripheral, let writeChar, peripheral.canSendWriteWithoutResponse else { return }
        peripheral.writeValue(
            Data(Command.requestStatus.bytes), for: writeChar, type: .withoutResponse)
    }

    func requestLastRecord() async -> BeltStatus? {
        await withCheckedContinuation { continuation in
            self.lastRecordContinuation = continuation
            self.send(.requestLastRecord)
            // Safety timeout so the backfill path never hangs.
            Task {
                try? await Task.sleep(for: .seconds(2))
                self.resolveLastRecord(nil)
            }
        }
    }

    private func resolveLastRecord(_ status: BeltStatus?) {
        lastRecordContinuation?.resume(returning: status)
        lastRecordContinuation = nil
    }

    // The belt never pushes status unsolicited — poll it ~every 750 ms (like the
    // official app) so steps, speed and time stay live.
    private func startPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                self.requestStatus()
                // If the belt has gone quiet (e.g. powered off), drop "connected".
                if self.isStale { self.isConnected = false }
                // Poll fast while moving for smooth live data; slowly while idle.
                let moving = self.latest?.isMoving ?? false
                try? await Task.sleep(for: .milliseconds(moving ? 750 : 2000))
            }
        }
    }

    private func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }

    /// True when no status has been decoded within `staleAfter` seconds.
    private var isStale: Bool {
        guard let lastStatusAt else { return false }
        return Date().timeIntervalSince(lastStatusAt) > Self.staleAfter
    }
}

extension WalkingPadController: @preconcurrency CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn {
            central.scanForPeripherals(withServices: nil)
        }
    }

    func centralManager(
        _ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any], rssi _: NSNumber
    ) {
        let name =
            (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name ?? ""
        guard name.contains("WalkingPad") || name.hasPrefix("KS-") else { return }
        central.stopScan()
        self.peripheral = peripheral
        peripheral.delegate = self
        central.connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        // `isConnected` is driven by live status freshness (see didUpdateValueFor),
        // not the raw link state — a powered-off belt can stay nominally connected.
        peripheral.discoverServices(nil)
    }

    func centralManager(
        _ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral,
        error: (any Error)?
    ) {
        isConnected = false
        writeChar = nil
        stopPolling()
        // Auto-reconnect with a short backoff.
        Task {
            try? await Task.sleep(for: .seconds(3))
            central.scanForPeripherals(withServices: nil)
        }
    }
}

extension WalkingPadController: @preconcurrency CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: (any Error)?) {
        peripheral.services?.forEach { peripheral.discoverCharacteristics(nil, for: $0) }
    }

    func peripheralIsReady(toSendWriteWithoutResponse peripheral: CBPeripheral) {
        flushWrites()
    }

    func peripheral(
        _ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService,
        error: (any Error)?
    ) {
        for characteristic in service.characteristics ?? [] {
            if characteristic.uuid == Self.writeUUID { writeChar = characteristic }
            if characteristic.uuid == Self.notifyUUID {
                peripheral.setNotifyValue(true, for: characteristic)
            }
        }
        startPolling()
    }

    func peripheral(
        _ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic,
        error: (any Error)?
    ) {
        guard characteristic.uuid == Self.notifyUUID, let data = characteristic.value else {
            return
        }
        let raw = [UInt8](data)
        // The stored last-run record is a distinct frame (0xF8 0xA7); resolve the
        // backfill request with it and don't feed it into the live pipeline.
        if lastRecordContinuation != nil, let record = StatusDecoder.decodeLastRecord(raw) {
            lastStatusAt = Date()
            isConnected = true
            resolveLastRecord(record)
            return
        }
        guard let status = StatusDecoder.decode(raw) else { return }
        lastStatusAt = Date()
        // Only publish on change so an idle belt (identical status each poll) doesn't
        // churn the UI / re-rasterise the menu-bar label every cycle.
        if !isConnected { isConnected = true }
        if latest != status { latest = status }
        statusContinuation.yield(status)
    }
}
