import Foundation

func run() throws {
  let args = Array(CommandLine.arguments.dropFirst())
  guard args.isEmpty || args == ["list"] || args == ["check"] || args == ["download"] else {
    throw PianoError("用法：./p125 [check|list|download|test]")
  }
  try PianoLink.withDevice { piano in
    try piano.check()
    print("Yamaha P-125 · Digital Piano · MIDI 双向通信及文件服务正常")
    if args == ["list"] {
      let files = try piano.list()
      for file in files { print(file) }
      print("文件连接已断开。")
    } else if args == ["download"] {
      let bytes = try piano.downloadRecording()
      let url = try LibraryFolder.music.save(bytes, name: "USERSONG00.MID")
      print("已下载并校验 \(bytes.count) 字节 · \(url.path)")
    }
  }
}

do { try run() } catch {
  FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
  exit(1)
}
