import CoreMIDI
import Foundation

func requireOK(_ status: OSStatus) throws {
  if status != noErr { throw PianoError("CoreMIDI 错误 \(status)") }
}

private func label(_ object: MIDIObjectRef, _ key: CFString) -> String? {
  var value: Unmanaged<CFString>?
  guard MIDIObjectGetStringProperty(object, key, &value) == noErr else { return nil }
  return value?.takeRetainedValue() as String?
}

func endpoints() throws -> (MIDIEndpointRef, MIDIEndpointRef) {
  var pairs = [(MIDIEndpointRef, MIDIEndpointRef)]()
  for index in 0..<MIDIGetNumberOfDevices() {
    let device = MIDIGetDevice(index)
    var offline: Int32 = 0
    guard label(device, kMIDIPropertyManufacturer) == "Yamaha Corporation",
      label(device, kMIDIPropertyModel) == "Digital Piano",
      MIDIObjectGetIntegerProperty(device, kMIDIPropertyOffline, &offline) == noErr,
      offline == 0
    else { continue }
    for number in 0..<MIDIDeviceGetNumberOfEntities(device) {
      let entity = MIDIDeviceGetEntity(device, number)
      if MIDIEntityGetNumberOfSources(entity) == 1 && MIDIEntityGetNumberOfDestinations(entity) == 1
      {
        pairs.append((MIDIEntityGetSource(entity, 0), MIDIEntityGetDestination(entity, 0)))
      }
    }
  }
  if pairs.isEmpty { throw PianoError("请打开 P-125 并连接 USB 数据线，然后点刷新。") }
  guard pairs.count == 1 else {
    throw PianoError("发现 \(pairs.count) 个在线的 Yamaha Digital Piano 端口对，请只连接一台琴。")
  }
  return pairs[0]
}

private final class Inbox {
  let condition = NSCondition()
  var stream = SysExStream()
  var replies = [Bytes]()

  func receive(_ packets: UnsafePointer<MIDIPacketList>) {
    condition.lock()
    defer { condition.unlock() }
    for packet in packets.unsafeSequence() {
      for message in stream.feed(Array(packet.bytes())) {
        if message.starts(with: Piano.prefix) || message.starts(with: Piano.dataPrefix)
          || message.starts(with: [0xf0, 0x7e]) {
          replies.append(message)
          condition.signal()
        }
      }
    }
  }

  func exchange(_ bytes: Bytes, port: MIDIPortRef, target: MIDIEndpointRef) throws -> Bytes {
    let expected = bytes == Piano.identity ? Bytes([0xf0, 0x7e]) : Piano.prefix
    condition.lock()
    stream = SysExStream()
    replies.removeAll()
    condition.unlock()

    let capacity = 16384
    let storage = UnsafeMutableRawPointer.allocate(byteCount: capacity, alignment: 8)
    defer { storage.deallocate() }
    do {
      let list = storage.bindMemory(to: MIDIPacketList.self, capacity: 1)
      let packet = MIDIPacketListInit(list)
      guard bytes.count < capacity - 64 else { throw PianoError("MIDI 请求过长。") }
      _ = MIDIPacketListAdd(list, capacity, packet, 0, bytes.count, bytes)
      try requireOK(MIDISend(port, target, list))
    }
    condition.lock()
    defer { condition.unlock() }
    let deadline = Date(timeIntervalSinceNow: 3)
    while true {
      if let reply = replies.first(where: {
        $0.starts(with: expected) || (bytes == Piano.nextBlock && $0.starts(with: Piano.dataPrefix))
      }) { return reply }
      if !condition.wait(until: deadline) { throw PianoError("等待琴的回复超时，请确认琴已开机，且没有播放或录音。") }
    }
  }
}

enum PianoLink {
  static func withDevice<T>(_ action: (Piano) throws -> T) throws -> T {
    var client = MIDIClientRef()
    var input = MIDIPortRef()
    var output = MIDIPortRef()
    try requireOK(MIDIClientCreateWithBlock("P-125" as CFString, &client, nil))
    defer { MIDIClientDispose(client) }
    let (source, target) = try endpoints()
    let inbox = Inbox()
    try requireOK(
      MIDIInputPortCreateWithBlock(client, "P-125 In" as CFString, &input) { packets, _ in
        inbox.receive(packets)
      })
    try requireOK(MIDIOutputPortCreate(client, "P-125 Out" as CFString, &output))
    try requireOK(MIDIPortConnectSource(input, source, nil))
    let piano = Piano { try inbox.exchange($0, port: output, target: target) }
    return try action(piano)
  }
}
