import Foundation

struct SysExStream {
  private var partial = [UInt8]()

  mutating func feed(_ bytes: [UInt8]) -> [[UInt8]] {
    var messages = [[UInt8]]()
    for byte in bytes {
      switch byte {
      case 0xf8...0xff: continue  // real-time MIDI can occur between SysEx bytes
      case 0xf0: partial = [byte]
      case 0xf7:
        if !partial.isEmpty { messages.append(partial + [byte]) }
        partial = []
      case 0...0x7f where !partial.isEmpty && partial.count < 4096:
        partial.append(byte)
      default: partial = []
      }
    }
    return messages
  }
}

typealias Bytes = [UInt8]
struct PianoError: LocalizedError {
  let message: String
  init(_ message: String) { self.message = message }
  var errorDescription: String? { message }
}
struct Piano {
  let request: (Bytes) throws -> Bytes
  static let prefix: Bytes = [0xf0, 0x43, 0x50, 0]
  static let dataPrefix: Bytes = [0xf0, 0x43, 0x50, 1]
  static let nextBlock = prefix + [3, 0, 0xf7]
  static let identity: Bytes = [0xf0, 0x7e, 0x7f, 6, 1, 0xf7]

  func query(_ command: Bytes) throws -> Bytes {
    let response = try request(Self.prefix + command + [0xf7])
    guard response.starts(with: Self.prefix), response.last == 0xf7 else {
      throw PianoError("收到不完整的 Yamaha 回复。")
    }
    return Array(response.dropFirst(4).dropLast())
  }

  private func ensureIdle() throws {
    guard try query([0, 1, 1]) == [0, 1, 2, 0] else {
      throw PianoError("琴上已有文件连接或状态未知。请先退出其他传输程序。")
    }
  }

  func check() throws {
    try ensureIdle()
    let id = try request(Self.identity)
    let model: Bytes = [0xf0, 0x7e, 0x7f, 6, 2, 0x43, 0, 0x43, 0x4d, 0x1f]
    guard id.count == 15, id.starts(with: model), id.last == 0xf7 else {
      throw PianoError("设备身份与已验证的 P-125 不匹配，已停止。")
    }
    guard try query([0, 0, 1]).starts(with: [0, 0, 2]),
      try query([0, 2, 1]).starts(with: [0, 2, 2])
    else {
      throw PianoError("文件服务未返回有效回复。")
    }
  }

  private func session(_ enable: Bool) throws {
    let flag: UInt8 = enable ? 1 : 0
    var reply = try query([0, 1, 0, flag])
    if !enable && reply == [3, 5] {
      // The first close after an interrupted read only cancels the file stream.
      Thread.sleep(forTimeInterval: 0.12)
      reply = try query([0, 1, 0, 0])
    }
    guard reply == [0, 1, 2, flag] else {
      throw PianoError(enable ? "无法建立文件连接。" : "未确认文件连接已断开。")
    }
  }

  func connected<T>(_ body: () throws -> T) throws -> T {
    try ensureIdle()
    let result: T
    do {
      try session(true)
      result = try body()
    } catch {
      do { try session(false) } catch let closeError {
        throw PianoError("\(error.localizedDescription) \(closeError.localizedDescription)")
      }
      throw error
    }
    try session(false)
    return result
  }

  func readDirectory() throws -> (String, [Song]) {
    let drive = try query([5, 0x0b, 0, 0])
    guard drive.starts(with: [5, 0x0b, 1]) else { throw PianoError("未读到琴内存储。") }
    let root = try directory("")
    let children = root.contains { $0.path == "USER FILES/" } ? try directory("USER FILES/") : []
    return (try name(drive), root + children)
  }

  func list() throws -> [String] {
    try connected {
      let (drive, entries) = try readDirectory()
      return [drive] + entries.map { $0.path }
    }
  }

  func songs() throws -> [Song] {
    try connected { try readDirectory().1.filter { $0.isMIDI } }
  }

  // The P-125 wraps each group of seven ASCII bytes with a high-bit mask.
  static func packedName(_ name: String) -> Bytes {
    var packed = Bytes()
    for (i, b) in (Array(name.utf8) + [0]).enumerated() {
      if i % 7 == 0 { packed.append(0) }
      packed.append(b)
    }
    return packed
  }

  private func directory(_ folder: String) throws -> [Song] {
    let packed = Self.packedName("0:\\" + folder.replacingOccurrences(of: "/", with: "\\") + "*.*")
    var result = [Song]()
    var command: Bytes = [5, 4, 0, 0x3f, 0, UInt8(packed.count)] + packed
    for _ in 0..<256 {
      let entry = try query(command)
      if entry == [5, 0x7f, 1, 1, 1, 0x42, 0, 0] { return result }
      guard entry.count > 4, entry.starts(with: [5, 4, 1]) || entry.starts(with: [5, 5, 1]) else {
        throw PianoError("目录请求未获确认。")
      }
      let file = try name(entry)
      if file != "." && file != ".." {
        result.append(
          Song(path: folder + file + (entry[3] & 0x10 == 0 ? "" : "/"), size: Self.fileSize(entry)))
      }
      command = [5, 5, 0]
    }
    throw PianoError("目录条目超出预期，已停止查询。")
  }

  private func name(_ reply: Bytes) throws -> String {
    // Date and size fields have variable length. Find a length-prefixed suffix.
    let start = reply[1] == 0x0b ? 6 : 21
    for i in reply.indices.dropFirst(start) where i + 1 + Int(reply[i]) == reply.count {
      let data = reply.dropFirst(i + 1)
      guard !data.isEmpty, data.first == 0 else { continue }
      var ascii = Bytes()
      for (index, byte) in data.enumerated() {
        if index % 8 == 0 {
          guard byte == 0 else { throw PianoError("文件名包含暂不支持的非 ASCII 字符。") }
        } else if byte != 0 {
          ascii.append(byte)
        }
      }
      if !ascii.isEmpty && ascii.allSatisfy({ (32...126).contains($0) }) {
        return String(decoding: ascii, as: UTF8.self)
      }
    }
    throw PianoError("无法识别返回的文件名。")
  }
}

extension Piano {
  static func fileSize(_ data: Bytes) -> Int? {
    guard data.count > 21 else { return nil }
    let count = Int(data[18])
    guard (1...4).contains(count), data.count > 19 + count else { return nil }
    return data[19..<(19 + count)].reduce(0) { $0 * 128 + Int($1) }
  }
}

struct Song: Identifiable, Equatable {
  let path: String
  let size: Int?
  var id: String { path }
  var title: String { (path as NSString).lastPathComponent }
  var isRecording: Bool { path.uppercased() == "USER FILES/USERSONG00.MID" }
  var isMIDI: Bool { path.uppercased().hasSuffix(".MID") }
}
