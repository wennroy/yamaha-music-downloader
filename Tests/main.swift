import Foundation

var stream = SysExStream()
let parts: [UInt8] = [0xf0, 0x43, 0x50, 0, 0, 2, 2, 0x32] + Array(repeating: 0, count: 40)
let tail: [UInt8] = [0x27, 8, 0, 0, 2, 0, 3, 0x19, 0, 0, 0xf7]
precondition(stream.feed(parts).isEmpty)
precondition(stream.feed([0xfe] + tail) == [parts + tail], "Split Yamaha reply was lost")
precondition(
  stream.feed([0x90, 60, 90, 0xf0, 1, 0xf7, 0xf0, 2, 0xf7]) == [[0xf0, 1, 0xf7], [0xf0, 2, 0xf7]])
precondition(stream.feed([0xf0, 1, 0x90, 2, 3, 0xf7]).isEmpty)
print("SysEx tests passed")

let header: Bytes = [0xf0, 0x43, 0x50, 0]
func frame(_ data: Bytes) -> Bytes { header + data + [0xf7] }
let status = frame([0, 1, 1])
let openSession = frame([0, 1, 0, 1])
let closeSession = frame([0, 1, 0, 0])
var sent = [Bytes]()
var occupied = false
let piano = Piano { bytes in
  sent.append(bytes)
  switch bytes {
  case status: return frame([0, 1, 2, occupied ? 1 : 0])
  case openSession: return frame([0, 1, 2, 1])
  case closeSession: return frame([0, 1, 2, 0])
  default: throw PianoError("Timeout")
  }
}
do { _ = try piano.list() } catch {}
precondition(
  sent.first == status && sent.contains(openSession) && sent.last == closeSession,
  "Opening a session requires releasing it after a read failure")
sent = []
occupied = true
do { _ = try piano.list() } catch {}
precondition(sent == [status], "Must leave other sessions untouched")
print("Session cleanup tests passed")

func fromHex(_ string: String) -> Bytes {
  string.split(separator: " ").map { UInt8($0, radix: 16)! }
}
let root = fromHex("05 04 00 3F 00 08 00 30 3A 5C 2A 2E 2A 00")
let folder = fromHex(
  "05 04 00 3F 00 15 00 30 3A 5C 55 53 45 52 00 20 46 49 4C 45 53 5C 00 2A 2E 2A 00")
let responses = [
  status: frame([0, 1, 2, 0]),
  openSession: frame([0, 1, 2, 1]),
  closeSession: frame([0, 1, 2, 0]),
  frame([5, 11, 0, 0]): frame(
    fromHex("05 0B 01 42 00 00 0E 00 46 6C 61 73 68 20 4D 00 65 6D 6F 72 79")),
  frame(root): frame(
    fromHex(
      "05 04 01 10 31 39 38 30 20 30 20 30 20 30 20 30 20 30 01 00 00 0D 00 55 53 45 52 20 46 49 00 4C 45 53 00"
    )),
  frame(folder): frame(
    fromHex(
      "05 04 01 00 31 39 38 30 20 30 20 30 20 30 20 30 20 30 02 16 60 00 12 00 55 53 45 52 53 4F 4E 00 47 30 30 2E 4D 49 44 00 00"
    )),
  frame([5, 5, 0]): frame([5, 0x7f, 1, 1, 1, 0x42, 0, 0]),
]
let files = try? Piano { bytes in
  guard let answer = responses[bytes] else { throw PianoError("Unknown request") }
  return answer
}.list()
precondition(files == ["Flash Memory", "USER FILES/", "USER FILES/USERSONG00.MID"])
print("Directory tests passed")

let sampleMIDI = fromHex(
  "4D 54 68 64 00 00 00 06 00 00 00 01 01 E0 4D 54 72 6B 00 00 00 0D 00 90 3C 50 83 60 80 3C 00 00 FF 2F 00"
)
func isValidMIDI(_ data: Bytes) -> Bool { (try? MIDIFile.validate(data)) != nil }
precondition(isValidMIDI(sampleMIDI))
precondition(
  !isValidMIDI(Array(sampleMIDI.dropLast())),
  "Reject a truncated track before sending it to the piano")
precondition(!isValidMIDI([0, 1, 2, 3]))
var format2 = sampleMIDI
format2[9] = 2
precondition(!isValidMIDI(format2))
var invalid = sampleMIDI
invalid[24] = 0xff
precondition(!isValidMIDI(invalid))
print("MIDI validation tests passed")
sent = []
do { try piano.check() } catch {}
precondition(
  sent == [status], "Busy instruments ignore identity queries, test the Yamaha session first")
print("Busy device tests passed")
let recording = fromHex(
  "05 04 01 00 31 39 38 30 20 30 20 30 20 30 20 30 20 30 02 16 60 00 12 00 55 53 45 52 53 4F 4E 00 47 30 30 2E 4D 49 44 00 00"
)
precondition(Piano.fileSize(recording) == 2912)
precondition(Piano.fileSize([]) == nil)
print("File size tests passed")

// Encoded fragments of sampleMIDI. No real recording or hardware is needed.
let getRecording = frame(fromHex(
  "06 00 01 00 22 00 30 3A 5C 55 53 45 52 00 20 46 49 4C 45 53 5C 00 55 53 45 52 53 4F 4E 00 47 30 30 2E 4D 49 44 00 00"))
let firstPacket = fromHex(
  "F0 43 50 01 00 1B 02 02 00 00 4D 54 68 64 00 00 00 01 06 00 00 00 01 01 60 00 4D 54 72 6B 00 00 00 28 F7")
let lastPacket = fromHex(
  "F0 43 50 01 00 13 02 02 01 12 0D 00 10 3C 50 03 60 44 00 3C 00 00 7F 2F 00 2F F7")
func readFixture(_ packets: [Bytes], declaredSize: UInt8 = 35) -> Bytes? {
  var remaining = packets[...]
  var started = false
  var cancelled = false
  var closed = false
  var fixture = responses
  var entry = recording
  entry.replaceSubrange(18...20, with: [1, 35])
  fixture[frame(folder)] = frame(entry)
  let receiver = Piano { command in
    switch command {
    case getRecording:
      started = true
      return frame([6, 1, 0, 1, declaredSize, 10] + Bytes(repeating: 0, count: 10)
        + Array(entry.suffix(20)))
    case frame([3, 0]):
      precondition(started)
      guard let packet = remaining.popFirst() else { throw PianoError("timeout") }
      return packet
    case frame([3, 3]):
      precondition(started && remaining.isEmpty)
      started = false
      return frame([5, 127, 1, 0, 1, 0, 0, 0])
    case closeSession:
      if started {
        started = false
        cancelled = true
        return frame([3, 5])
      }
      closed = true
      return frame([0, 1, 2, 0])
    default:
      guard let reply = fixture[command] else { preconditionFailure("Unexpected command") }
      return reply
    }
  }
  let file = try? receiver.downloadRecording()
  precondition(closed && !started, "Always release the instrument after a download")
  if file != nil { precondition(!cancelled) }
  return file
}
let endPacket = frame([3, 2])
precondition(readFixture([firstPacket, lastPacket, endPacket]) == sampleMIDI)
var damaged = lastPacket
damaged[12] ^= 1
precondition(readFixture([firstPacket, damaged, endPacket]) == nil)
precondition(readFixture([lastPacket, firstPacket, endPacket]) == nil)
precondition(readFixture([firstPacket, endPacket]) == nil)
precondition(readFixture([firstPacket, lastPacket]) == nil)
precondition(readFixture([firstPacket, lastPacket, endPacket], declaredSize: 36) == nil)
print("Recording download and interrupted transfer tests passed")

let rootDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
defer { try? FileManager.default.removeItem(at: rootDir) }
let folderStore = LibraryFolder(url: rootDir)
let saved = try folderStore.save(sampleMIDI, name: "Take.mid")
let other = try folderStore.save(sampleMIDI, name: "Take.mid")
precondition(other != saved, "Never overwrite a previous download")
let restored = try Data(contentsOf: saved)
precondition(Array(restored) == sampleMIDI)
precondition(folderStore.items().count == 2)
precondition((try? folderStore.save(sampleMIDI, name: "../Take.mid")) == nil)
print("Local backup tests passed")

var writer = TakeWriter()
writer.input([0xf8, 0xfe], seconds: 0)
precondition(writer.noteCount == 0 && writer.midi().isEmpty)
writer.input([0xc0, 1, 0x90, 60, 100, 64, 90, 0xf8], seconds: 0.01)
writer.input([0xb0, 64, 127], seconds: 0.15)
writer.input([0x80, 60, 0, 64, 0, 0xb0, 64, 0], seconds: 0.51)
let result = writer.midi()
precondition(
  writer.noteCount == 2 && isValidMIDI(result), "Convert captured keys and pedal to MIDI")
precondition(result.suffix(4) == [0, 0xff, 0x2f, 0])
print("Recording tests passed")

let play = try MIDIFile.timeline(sampleMIDI)
precondition(play.count == 2 && abs(play.last!.seconds - 0.5) < 0.001, "Preserve tick timing")
let replay = try MIDIFile.timeline(result)
precondition(replay.count == 7 && abs(replay.last!.seconds - 0.5) < 0.001)
let tempoMIDI =
  fromHex(
    "4D 54 68 64 00 00 00 06 00 01 00 02 01 E0 4D 54 72 6B 00 00 00 0B 00 FF 51 03 0F 42 40 00 FF 2F 00"
  ) + Array(sampleMIDI.dropFirst(14))
let slower = try MIDIFile.timeline(tempoMIDI)
precondition(slower.count == 2 && abs(slower.last!.seconds - 1) < 0.001)
print("Playback timing tests passed")

#if MIDI_LOOPBACK
  import CoreMIDI

  // The test never resolves or opens the hardware endpoints. Both sides are virtual.
  var testClient = MIDIClientRef()
  var testOutput = MIDIEndpointRef()
  var testInput = MIDIEndpointRef()
  try requireOK(MIDIClientCreateWithBlock("Piano Transfer Tests" as CFString, &testClient, nil))
  defer { MIDIClientDispose(testClient) }
  try requireOK(MIDISourceCreate(testClient, "PT Test Source" as CFString, &testInput))
  let loopback = testInput
  try requireOK(
    MIDIDestinationCreateWithBlock(testClient, "PT Test Destination" as CFString, &testOutput) {
      list, _ in
      MIDIReceived(loopback, list)
    })
  let input = Recorder()
  try input.start(source: testInput)
  let testPlayer = Playback()
  try testPlayer.play(result, destination: testOutput) { _ in }
  usleep(120000)
  input.stop()
  let replayed = input.snapshot()
  precondition(replayed.noteCount == 2 && isValidMIDI(replayed.midi()))
  let timed = try MIDIFile.timeline(replayed.midi())
  precondition(timed.contains(where: { $0.bytes == [0xb0, 64, 127] }))
  precondition(
    timed.contains(where: { $0.bytes == [0x80, 60, 0] && abs($0.seconds - 0.5) < 0.12 }))
  print("CoreMIDI loopback passed")
#endif
