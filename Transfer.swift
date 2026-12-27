import Foundation

extension Piano {
  // Limit file reads to the user recording tested on the P-125.
  func downloadRecording(expected: Song? = nil) throws -> Bytes {
    let data = try connected {
      guard let song = try readDirectory().1.first(where: { $0.isRecording }),
        expected == nil || expected == song, let size = song.size,
        (1...MIDIFile.limit).contains(size)
      else { throw PianoError("未找到有效的用户录音，或曲目已变化。请刷新曲目。") }
      let path = Self.packedName("0:\\USER FILES\\USERSONG00.MID")
      let header = try query([6, 0, 1, 0, UInt8(path.count)] + path)
      let name = Self.packedName("USERSONG00.MID")
      let mismatch = PianoError("琴返回的录音名称或大小与目录不符。请刷新曲目。")
      guard header.count >= 4, header.starts(with: [6, 1, 0]) else { throw mismatch }
      let end = 4 + Int(header[3])
      guard (5...8).contains(end), end < header.count,
        header[4..<end].reduce(0, { $0 * 128 + Int($1) }) == size,
        header.dropFirst(end + 1 + Int(header[end])).elementsEqual([0, UInt8(name.count)] + name)
      else { throw mismatch }

      var result = Bytes()
      result.reserveCapacity(size)
      var sequence: UInt8 = 0
      while true {
        let packet = try request(Self.nextBlock)
        if packet == Self.prefix + [3, 2, 0xf7] {
          let status = try query([3, 3])
          guard status == [5, 0x7f, 1, 0, 1, 0, 0, 0], result.count == size else {
            throw PianoError("琴未确认传输完成，或录音长度不符。")
          }
          return result
        }
        try Self.appendBlock(packet, sequence: sequence, to: &result)
        guard result.count <= size else { throw mismatch }
        sequence = (sequence + 1) & 0x7f
      }
    }
    try MIDIFile.validate(data)
    return data
  }

  private static func appendBlock(_ packet: Bytes, sequence: UInt8, to output: inout Bytes) throws {
    guard packet.count >= 13, packet.starts(with: dataPrefix), packet.last == 0xf7,
      Int(packet[4]) * 128 + Int(packet[5]) == packet.count - 8,
      packet[6] == 2, packet[7] == 2, packet[8] == sequence,
      packet[6..<(packet.count - 1)].reduce(0, { $0 + Int($1) }) % 128 == 0
    else { throw PianoError("录音数据块的序号、长度或校验和错误。请重新下载。") }
    // Each mask supplies the high bits of the next one to seven bytes, MSB first.
    let end = packet.count - 2
    guard (end - 9) % 8 != 1 else { throw PianoError("录音数据块不完整。") }
    for pos in stride(from: 9, to: end, by: 8) {
      for i in 0..<min(7, end - pos - 1) {
        let highBit = (packet[pos] >> (6 - i)) & 1
        output.append(packet[pos + 1 + i] | (highBit << 7))
      }
    }
  }
}

/// Validate Standard MIDI framing, track boundaries, running status and end events.
/// Never re-serialize a user's recording when saving it.
enum MIDIFile {
  static let limit = 900 * 1024
  static func validate(_ bytes: Bytes) throws { _ = try parse(bytes, produceTimeline: false) }
  static func timeline(_ bytes: Bytes) throws -> [NoteEvent] {
    try parse(bytes, produceTimeline: true)
  }
  private static func parse(_ bytes: Bytes, produceTimeline: Bool) throws -> [NoteEvent] {
    var events: [(tick: Int, order: Int, data: Bytes, tempo: Int)] = []
    let invalid = PianoError("MIDI 文件不完整，或事件格式不正确。")
    guard bytes.count <= limit else { throw PianoError("这首曲子超过了 900 KB。") }
    var cursor = 0
    var end = bytes.count
    func take(_ count: Int) throws -> Int {
      guard cursor + count <= end else { throw invalid }
      var result = 0
      for _ in 0..<count {
        result = (result << 8) | Int(bytes[cursor])
        cursor += 1
      }
      return result
    }
    func length() throws -> Int {
      var result = 0
      for _ in 0..<4 {
        let n = try take(1)
        result = result * 128 + (n & 127)
        if n < 128 { return result }
      }
      throw invalid
    }
    guard try take(4) == 0x4d54_6864, try take(4) == 6 else { throw invalid }
    let format = try take(2)
    let tracks = try take(2)
    let division = try take(2)
    guard (format == 0 && tracks == 1) || (format == 1 && tracks > 0), division != 0
    else { throw PianoError("P-125 支持标准 MIDI 格式 0 或 1。") }
    for _ in 0..<tracks {
      end = bytes.count
      guard try take(4) == 0x4d54_726b else { throw invalid }
      let size = try take(4)
      end = cursor + size
      guard end <= bytes.count else { throw invalid }
      var tick = 0
      var status = 0
      var ended = false
      while cursor < end {
        tick += try length()
        guard cursor < end else { throw invalid }
        if bytes[cursor] >= 128 { status = try take(1) }
        switch status {
        case 0x80...0xef:
          let first = cursor
          for _ in 0..<((0xc0...0xdf).contains(status) ? 1 : 2) {
            if try take(1) >= 128 { throw invalid }
          }
          // Allow only note, voice, pedal and pitch messages. Never replay file SysEx.
          let kind = status & 0xf0
          if produceTimeline
            && ([0x80, 0x90, 0xc0, 0xe0].contains(kind)
              || (kind == 0xb0 && [0, 1, 7, 10, 11, 32, 64, 66, 67, 91, 93].contains(bytes[first])))
          {
            events.append((tick, events.count, [UInt8(status)] + bytes[first..<cursor], 0))
          }
        case 0xf0, 0xf7, 0xff:
          let meta = status == 0xff ? try take(1) : -1
          let n = try length()
          guard cursor + n <= end else { throw invalid }
          if meta == 0x51 && n == 3 && produceTimeline {
            let tempo = bytes[cursor..<(cursor + 3)].reduce(0) { $0 * 256 + Int($1) }
            guard tempo > 0 else { throw invalid }
            events.append((tick, events.count, [], tempo))
          }
          cursor += n
          if meta == 0x2f {
            guard n == 0, cursor == end else { throw invalid }
            ended = true
          }
          status = 0
        default: throw invalid
        }
      }
      guard ended else { throw invalid }
    }
    guard cursor == bytes.count else { throw invalid }
    guard produceTimeline else { return [] }
    guard division < 0x8000 else { throw PianoError("暂不支持 SMPTE 时间码。") }
    events.sort { ($0.tick, $0.order) < ($1.tick, $1.order) }
    var time = 0.0
    var previous = 0
    var tempo = 500000
    var result = [NoteEvent]()
    for e in events {
      time += Double(e.tick - previous) * Double(tempo) / 1e6 / Double(division)
      previous = e.tick
      if e.tempo > 0 {
        tempo = e.tempo
      } else {
        result.append(NoteEvent(seconds: time, bytes: e.data))
      }
    }
    return result
  }
}

struct LibraryFolder {
  let url: URL
  static let music = LibraryFolder(
    url: FileManager.default.urls(for: .musicDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("Piano Transfer", isDirectory: true))
  func save(_ bytes: Bytes, name: String) throws -> URL {
    guard !name.contains("/"), !name.contains("\\"), !name.contains(":"), !name.hasPrefix("."),
      name.lowercased().hasSuffix(".mid")
    else { throw PianoError("无法保存这个文件名。") }
    try MIDIFile.validate(bytes)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    let data = Data(bytes)
    for i in 1...1000 {
      let file = url.appendingPathComponent(i == 1 ? name : "\(name.dropLast(4)) \(i).mid")
      do {
        try data.write(to: file, options: .withoutOverwriting)
      } catch CocoaError.fileWriteFileExists { continue }
      guard try Data(contentsOf: file) == data else { throw PianoError("本地文件校验失败。") }
      return file
    }
    throw PianoError("同名文件太多。")
  }
  func items() -> [URL] {
    let urls =
      (try? FileManager.default.contentsOfDirectory(
        at: url, includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey],
        options: [.skipsHiddenFiles])) ?? []
    return urls.filter {
      $0.pathExtension.lowercased() == "mid"
        && (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
    }.sorted { $0.dateModified > $1.dateModified }
  }
}
extension URL {
  var dateModified: Date {
    (try? resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
      ?? .distantPast
  }
}

struct NoteEvent {
  let seconds: Double
  let bytes: Bytes
}
