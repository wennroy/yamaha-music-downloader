import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum SectionID: String, CaseIterable, Identifiable {
  case device = "琴内曲目"
  case local = "本机曲库"
  var id: Self { self }
  var symbol: String { self == .device ? "pianokeys" : "music.note.house" }
}

@MainActor
final class Store: ObservableObject {
  @Published var section = SectionID.device
  @Published var songs = [Song]()
  @Published var local = LibraryFolder.music.items()
  @Published var online = false
  @Published var scanning = false
  @Published var downloading = false
  @Published var detail = "正在检查 USB 连接…"
  @Published var problem: String?
  @Published var success: String?
  @Published var elapsed = 0
  @Published var notes = 0
  @Published var recording = false
  @Published var playing: URL?
  @Published var fraction: Double = 0
  @Published var search = ""
  @Published var pendingPlay: URL?
  private var recorder: Recorder?
  private var timer: Timer?
  private var player: Playback?
  private var unsaved: Bytes?
  private var begun = false
  var working: Bool { scanning || downloading || recording || playing != nil }
  var hasTake: Bool { unsaved != nil }
  var safeToExit: Bool { !working && !hasTake }

  func start() {
    guard !begun else { return }
    begun = true
    refresh()
  }
  func checkCable() {
    guard !scanning else { return }
    if online && (try? endpoints()) == nil {
      if recording || playing != nil { finish() }
      online = false
      songs = []
      detail = "连接已断开。请接回 USB 线，再点刷新。"
    }
  }

  func refresh() {
    guard !working else { return }
    local = LibraryFolder.music.items()
    scanning = true
    success = nil
    Task {
      do {
        let listing = try await Task.detached {
          try PianoLink.withDevice { piano -> [Song] in
            try piano.check()
            return try piano.songs()
          }
        }.value
        songs = listing
        online = true
        detail = "Digital Piano"
      } catch {
        songs = []
        online = false
        detail = error.localizedDescription
      }
      scanning = false
    }
  }

  func download(_ song: Song) {
    guard online, !working, song.isRecording else { return }
    downloading = true
    success = nil
    Task {
      defer { downloading = false }
      do {
        let url = try await Task.detached {
          let data = try PianoLink.withDevice { piano in
            try piano.check()
            return try piano.downloadRecording(expected: song)
          }
          return try LibraryFolder.music.save(data, name: song.title)
        }.value
        local = LibraryFolder.music.items()
        search = ""
        section = .local
        success = "\(url.lastPathComponent) 已下载并校验"
      } catch { problem = error.localizedDescription }
    }
  }

  func record() {
    guard !working else { return }
    if hasTake {
      saveTake()
      return
    }
    guard online else { return }
    let input = Recorder()
    do {
      try input.start()
      recorder = input
      recording = true
      notes = 0
      elapsed = 0
      success = nil
      let start = Date()
      timer = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { [weak self] _ in
        Task { @MainActor in
          guard let self, self.recording, let input = self.recorder else { return }
          let snap = input.snapshot()
          self.notes = snap.noteCount
          self.elapsed = Int(Date().timeIntervalSince(start))
          if snap.stopped || snap.tooLong { self.finish() }
        }
      }
    } catch { problem = error.localizedDescription }
  }

  func finish() {
    if let player {
      player.cancel()
      return
    }
    guard let input = recorder else { return }
    timer?.invalidate()
    timer = nil
    input.stop()
    recorder = nil
    recording = false
    let snap = input.snapshot()
    if snap.noteCount == 0 {
      problem = "没有收到音符，未创建空文件。请弹奏琴键，并确认琴的 MIDI 发送通道已打开。"
      return
    }
    unsaved = snap.midi()
    saveTake()
    if snap.tooLong { problem = "已达到单个录音大小上限，后续音符未录入。" }
  }

  private func saveTake() {
    guard let data = unsaved else { return }
    let formatter = DateFormatter()
    formatter.dateFormat = "yyyy-MM-dd HH.mm.ss"
    do {
      let url = try LibraryFolder.music.save(
        data, name: "P-125 \(formatter.string(from:Date())).mid")
      unsaved = nil
      local = LibraryFolder.music.items()
      section = .local
      search = ""
      success = "\(url.lastPathComponent) 已保存"
    } catch { problem = "未能写入本机，录音仍在内存里，可以重试。\n" + error.localizedDescription }
  }

  func showFolder() {
    do {
      try FileManager.default.createDirectory(
        at: LibraryFolder.music.url, withIntermediateDirectories: true)
      NSWorkspace.shared.open(LibraryFolder.music.url)
    } catch { problem = error.localizedDescription }
  }
  func importFiles(_ urls: [URL]) {
    guard !working else { return }
    var failures = [String]()
    for url in urls {
      do {
        let bytes = try Self.load(url)
        let name = url.deletingPathExtension().lastPathComponent + ".mid"
        _ = try LibraryFolder.music.save(bytes, name: name)
      } catch { failures.append(url.lastPathComponent + " · " + error.localizedDescription) }
    }
    local = LibraryFolder.music.items()
    section = .local
    search = ""
    let count = urls.count - failures.count
    if count > 0 { success = "已将 \(count) 首曲目复制到本机曲库" }
    if !failures.isEmpty { problem = failures.prefix(3).joined(separator: "\n") }
  }
  func chooseFiles() {
    let panel = NSOpenPanel()
    panel.allowedContentTypes = [.midi]
    panel.allowsMultipleSelection = true
    panel.prompt = "导入曲库"
    if panel.runModal() == .OK { importFiles(panel.urls) }
  }
  private static func load(_ url: URL) throws -> Bytes {
    let metadata = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
    guard metadata.isRegularFile == true, let size = metadata.fileSize, size <= MIDIFile.limit
    else {
      throw PianoError("请选择不超过 900 KB 的 MIDI 文件。")
    }
    let bytes = Bytes(try Data(contentsOf: url))
    try MIDIFile.validate(bytes)
    return bytes
  }
  func play(_ url: URL) {
    guard !working && online else { return }
    let playback = Playback()
    do {
      let bytes = try Self.load(url)
      player = playback
      playing = url
      success = nil
      fraction = 0
      Task {
        do {
          try await Task.detached {
            try playback.play(bytes) { n in
              Task { @MainActor in
                if self.player === playback { self.fraction = n }
              }
            }
          }.value
        } catch { problem = error.localizedDescription }
        player = nil
        playing = nil
      }
    } catch { problem = error.localizedDescription }
  }
}
