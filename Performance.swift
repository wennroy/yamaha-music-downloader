import CoreAudio
import CoreMIDI
import Foundation

struct TakeWriter {
  private var channel: UInt8 = 0
  private var pending = Bytes()
  private var track = Bytes()
  private var start: Double?
  private var previous = 0
  private(set) var noteCount = 0
  private(set) var stopped = false
  private(set) var tooLong = false

  mutating func input(_ bytes: Bytes, seconds: Double) {
    for b in bytes {
      if b == 0xfc && noteCount > 0 { stopped = true }
      if b >= 0xf8 { continue }
      if b >= 128 {
        channel = b < 240 ? b : 0
        pending.removeAll(keepingCapacity: true)
        continue
      }
      guard channel != 0 else { continue }
      pending.append(b)
      guard pending.count == ((0xc0...0xdf).contains(channel) ? 1 : 2) else { continue }
      let isNote = channel & 0xf0 == 0x90 && b > 0
      if isNote { noteCount += 1 }
      if isNote && start == nil { start = seconds }
      let time = max(previous, Int((1000 * (seconds - (start ?? seconds))).rounded()))
      var n = min(0x0fff_ffff, time - previous)
      var delta = [UInt8(n & 127)]
      while n > 127 {
        n >>= 7
        delta.insert(UInt8(n & 127) | 128, at: 0)
      }
      if track.count + 40 > MIDIFile.limit {
        tooLong = true
        return
      }
      track += delta + [channel] + pending
      previous = time
      pending.removeAll(keepingCapacity: true)
    }
  }
  // 500 ticks per quarter at 120 BPM yields 1 tick per millisecond.
  func midi() -> Bytes {
    guard noteCount > 0 else { return [] }
    let header: Bytes = [77, 84, 104, 100, 0, 0, 0, 6, 0, 0, 0, 1, 1, 244, 77, 84, 114, 107]
    let length = UInt32(track.count + 4).bigEndian
    return header + withUnsafeBytes(of: length) { Array($0) } + track + [0, 255, 47, 0]
  }
}

final class Recorder {
  private var client = MIDIClientRef()
  private let lock = NSLock()
  private var writer = TakeWriter()
  func snapshot() -> TakeWriter {
    lock.lock()
    defer { lock.unlock() }
    return writer
  }
  private func receive(_ list: UnsafePointer<MIDIPacketList>) {
    lock.lock()
    defer { lock.unlock() }
    for packet in list.unsafeSequence() {
      let t = packet.pointee.timeStamp == 0 ? AudioGetCurrentHostTime() : packet.pointee.timeStamp
      writer.input(Array(packet.bytes()), seconds: Double(AudioConvertHostTimeToNanos(t)) / 1e9)
    }
  }
  func start(source: MIDIEndpointRef? = nil) throws {
    var port = MIDIPortRef()
    try requireOK(MIDIClientCreateWithBlock("Piano Take" as CFString, &client, nil))
    let source = try source ?? endpoints().0
    try requireOK(
      MIDIInputPortCreateWithBlock(client, "Record" as CFString, &port) { [weak self] list, _ in
        self?.receive(list)
      })
    try requireOK(MIDIPortConnectSource(port, source, nil))
  }
  func stop() {
    if client != 0 {
      MIDIClientDispose(client)
      client = 0
    }
  }
  deinit { stop() }
}

final class Playback {
  private let lock = NSLock()
  private var isStopped = false
  func cancel() {
    lock.lock()
    isStopped = true
    lock.unlock()
  }
  var cancelled: Bool {
    lock.lock()
    defer { lock.unlock() }
    return isStopped
  }

  func play(
    _ bytes: Bytes, destination: MIDIEndpointRef? = nil, progress: @escaping (Double) -> Void
  ) throws {
    let events = try MIDIFile.timeline(bytes)
    guard let last = events.last,
      events.contains(where: { $0.bytes[0] & 0xf0 == 0x90 && $0.bytes[2] > 0 })
    else {
      throw PianoError("这份 MIDI 没有可以播放的音符。")
    }
    var client = MIDIClientRef()
    var port = MIDIPortRef()
    try requireOK(MIDIClientCreateWithBlock("Piano Player" as CFString, &client, nil))
    defer { MIDIClientDispose(client) }
    let target = try destination ?? endpoints().1
    try requireOK(MIDIOutputPortCreate(client, "Play" as CFString, &port))
    func send(_ data: Bytes) throws {
      var buffer = MIDIPacketList()
      try withUnsafeMutablePointer(to: &buffer) { ptr in
        _ = MIDIPacketListAdd(
          ptr, MemoryLayout<MIDIPacketList>.size, MIDIPacketListInit(ptr), 0, data.count, data)
        try requireOK(MIDISend(port, target, ptr))
      }
    }
    var channels = Set<UInt8>()
    defer {
      for c in channels { for cc: UInt8 in [64, 66, 67, 123] { try? send([0xb0 | c, cc, 0]) } }
    }
    let start = ProcessInfo.processInfo.systemUptime
    var reported = -1.0
    for event in events {
      while true {
        if cancelled { return }
        let elapsed = ProcessInfo.processInfo.systemUptime - start
        if elapsed - reported >= 0.12 {
          reported = elapsed
          progress(min(1, elapsed / max(0.01, last.seconds)))
        }
        if elapsed >= event.seconds { break }
        Thread.sleep(forTimeInterval: min(0.012, event.seconds - elapsed))
      }
      channels.insert(event.bytes[0] & 15)
      try send(event.bytes)
    }
    progress(1)
  }
}
