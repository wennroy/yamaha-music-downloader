import AppKit
import SwiftUI

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
  weak var model: Store?
  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    guard let model, !model.safeToExit else { return .terminateNow }
    if model.recording || model.playing != nil { model.finish() }
    return model.safeToExit ? .terminateNow : .terminateCancel
  }
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main struct TransferApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
  @StateObject var store = Store()
  var body: some Scene {
    Window("Piano Transfer", id: "main") {
      MainWindow(store: store)
        .frame(minWidth: 820, minHeight: 550)
        .onAppear {
          delegate.model = store
          NSApp.setActivationPolicy(.regular)
          NSApp.activate(ignoringOtherApps: true)
          store.start()
        }
    }
    .windowResizability(.contentMinSize)
    .defaultSize(width: 1020, height: 674)
    .commands {
      CommandGroup(replacing: .newItem) {
        Button("导入 MIDI…") { store.chooseFiles() }.keyboardShortcut("o").disabled(store.working)
        Button("在访达中显示曲库") { store.showFolder() }.keyboardShortcut(
          "l", modifiers: [.command, .shift])
        Divider()
        Button("刷新连接") { store.refresh() }.keyboardShortcut("r").disabled(store.working)
      }
    }
  }
}

struct MainWindow: View {
  @ObservedObject var store: Store
  @Environment(\.colorScheme) var mode
  @State private var dropping = false
  @State private var helpOpen = false
  var selected: Bool { store.section == .device }
  var body: some View {
    NavigationSplitView {
      VStack(spacing: 0) {
        List(selection: $store.section) {
          Section("资料库") {
            ForEach(SectionID.allCases) { option in
              Label(option.rawValue, systemImage: option.symbol).tag(option)
            }
          }
        }.listStyle(.sidebar)
        HStack(spacing: 10) {
          Image(systemName: "cable.connector").font(.system(size: 18)).foregroundStyle(.secondary)
          VStack(alignment: .leading, spacing: 3) {
            Text("P-125").font(.system(size: 13, weight: .semibold))
            HStack(spacing: 5) {
              Circle().fill(store.online ? Color.green : Color.secondary).frame(width: 7, height: 7)
              Text(store.scanning ? "正在连接" : store.online ? "已连接" : "未连接").font(.caption)
                .foregroundStyle(.secondary)
            }
          }
          Spacer()
        }.padding(16)
      }
      .navigationSplitViewColumnWidth(min: 170, ideal: 196, max: 245)
      .toolbar(removing: .sidebarToggle)
    } detail: {
      VStack(spacing: 0) {
        ScrollView {
          VStack(alignment: .leading, spacing: 24) {
            if selected { hero }
            if !selected { localHeader }
            if let success = store.success {
              HStack {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                Text(success).lineLimit(1)
                Spacer()
                Button {
                  store.success = nil
                } label: {
                  Image(systemName: "xmark")
                }.buttonStyle(.plain)
              }.foregroundStyle(.secondary)
            }
            if selected { devicePanel } else { localPanel }
          }.padding(.horizontal, 30).padding(.top, 16).padding(.bottom, 28)
        }
        Spacer(minLength: 0)
        Divider()
        bottomBar
      }
      .background(Color(nsColor: .textBackgroundColor))
      .navigationTitle(store.section.rawValue)
      .toolbar {
        ToolbarItemGroup(placement: .primaryAction) {
          Button {
            store.refresh()
          } label: {
            Label("刷新", systemImage: "arrow.clockwise")
          }.disabled(store.working).help("刷新连接与曲目 ⌘R")
          Button {
            store.chooseFiles()
          } label: {
            Label("导入 MIDI", systemImage: "plus")
          }.disabled(store.working).help("导入 MIDI 到本机曲库 ⌘O")
          Button {
            helpOpen.toggle()
          } label: {
            Label("使用帮助", systemImage: "questionmark.circle")
          }
          .popover(isPresented: $helpOpen) { helpText }
        }
      }
    }.navigationSplitViewStyle(.balanced)
      .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in
        store.checkCable()
      }
      .dropDestination(for: URL.self) { urls, _ in
        guard !store.working else { return false }
        store.importFiles(urls)
        return true
      } isTargeted: {
        dropping = $0
      }
      .overlay {
        if dropping {
          RoundedRectangle(cornerRadius: 22).stroke(
            .blue, style: StrokeStyle(lineWidth: 3, dash: [8, 6])
          ).padding(8).allowsHitTesting(false)
        }
      }
      .alert(
        "无法完成操作",
        isPresented: Binding(get: { store.problem != nil }, set: { if !$0 { store.problem = nil } })
      ) {
        Button("好", role: .cancel) {}
      } message: {
        Text(store.problem ?? "")
      }
      .alert(
        "在 P-125 上播放？",
        isPresented: Binding(
          get: { store.pendingPlay != nil }, set: { if !$0 { store.pendingPlay = nil } }),
        presenting: store.pendingPlay
      ) { url in
        Button("播放") { store.play(url) }
        Button("取消", role: .cancel) {}
      } message: { url in
        Text("\(url.lastPathComponent)\n请先调低琴的音量。音符将通过 USB 实时发送，不会保存到琴内。")
      }
  }
  var hero: some View {
    HStack(spacing: 0) {
      VStack(alignment: .leading, spacing: 8) {
        Text("YAMAHA").tracking(2.7).font(.system(size: 11, weight: .bold)).foregroundStyle(
          .secondary)
        Text("P-125").font(.system(size: 37, weight: .semibold, design: .rounded))
        Label(store.online ? "Digital Piano" : "USB MIDI", systemImage: "cable.connector").font(
          .callout
        ).foregroundStyle(.secondary)
      }.padding(.leading, 26).frame(width: 163, alignment: .leading)
      Spacer(minLength: 12)
      Instrument().frame(maxWidth: 580).padding(.trailing, 26)
    }
    .frame(maxWidth: .infinity, minHeight: 162)
    .padding(.vertical, 12)
    .background(
      LinearGradient(
        colors: mode == .dark
          ? [Color(red: 0.12, green: 0.19, blue: 0.27), Color(red: 0.24, green: 0.30, blue: 0.38)]
          : [
            Color(red: 0.88, green: 0.93, blue: 0.99), Color(red: 0.93, green: 0.95, blue: 0.98),
            Color(red: 0.79, green: 0.86, blue: 0.95),
          ], startPoint: .topLeading, endPoint: .bottomTrailing),
      in: RoundedRectangle(cornerRadius: 21)
    )
    .opacity(store.online ? 1 : 0.76)
  }

  @ViewBuilder var devicePanel: some View {
    if store.scanning {
      ProgressView("正在读取琴内曲目…").frame(maxWidth: .infinity, minHeight: 145)
    } else if !store.online {
      VStack(spacing: 12) {
        Text("暂时无法连接").font(.title3.bold())
        Text(store.detail).foregroundStyle(.secondary).multilineTextAlignment(.center)
        Button("重新连接") { store.refresh() }.buttonStyle(.borderedProminent)
      }.frame(maxWidth: .infinity, minHeight: 160)
    } else {
      VStack(alignment: .leading, spacing: 14) {
        HStack {
          Text("闪存").font(.title2.weight(.semibold))
          Text("\(store.songs.count) 首").foregroundStyle(.secondary)
          Spacer()
          Text("只读").font(.callout).foregroundStyle(.secondary)
        }
        if store.songs.isEmpty {
          Text("没有找到 MIDI 曲目。").foregroundStyle(.secondary).padding(.vertical, 20)
        } else {
          ForEach(store.songs) { item in
            HStack(spacing: 14) {
              FileTile(
                color: item.isRecording ? .orange : .blue,
                symbol: item.isRecording ? "waveform" : "music.note")
              VStack(alignment: .leading, spacing: 5) {
                Text(item.title).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                Text(item.isRecording ? "用户录音  ·  USER FILES" : "外部曲目  ·  Flash Memory").font(
                  .callout
                ).foregroundStyle(.secondary)
              }
              Spacer()
              if let size = item.size {
                Text("\(size) 字节").foregroundStyle(.secondary).monospacedDigit()
              }
              if item.isRecording {
                Button {
                  store.download(item)
                } label: {
                  Label("下载原件", systemImage: "arrow.down.circle")
                }.buttonStyle(.borderedProminent).disabled(store.working)
              }
            }.padding(16).background(
              Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14))
          }
        }
        Label("下载会将用户录音复制到本机曲库。同名文件会自动编号，琴内原件保持不变。", systemImage: "info.circle")
          .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }
    }
  }
  var localHeader: some View {
    HStack {
      Button {
        store.showFolder()
      } label: {
        Label("在访达中显示", systemImage: "folder")
      }
      Spacer()
      TextField("搜索 MIDI 文件", text: $store.search)
        .textFieldStyle(.roundedBorder).frame(width: 170)
    }
  }
  @ViewBuilder var localPanel: some View {
    let items = store.local.filter {
      store.search.isEmpty || $0.lastPathComponent.localizedCaseInsensitiveContains(store.search)
    }
    if items.isEmpty {
      VStack(spacing: 14) {
        Image(systemName: "music.note.list").font(.system(size: 45, weight: .light))
          .foregroundStyle(Color.accentColor)
        Text(store.search.isEmpty ? "把 MIDI 文件拖到这里" : "没有匹配的曲目").font(.title2.weight(.semibold))
        Text("曲库位于「音乐」文件夹中的 Piano Transfer。").foregroundStyle(.secondary)
        Button("导入 MIDI…") { store.chooseFiles() }.buttonStyle(.borderedProminent).disabled(
          store.working)
      }.frame(maxWidth: .infinity, minHeight: 330)
    } else {
      LazyVStack(spacing: 0) {
        ForEach(items, id: \.self) { url in
          HStack(spacing: 12) {
            FileTile(color: .blue, symbol: "music.note")
            VStack(alignment: .leading, spacing: 4) {
              Text(url.lastPathComponent).font(.headline).lineLimit(1).truncationMode(.middle)
              Text(url.dateModified.formatted(date: .abbreviated, time: .shortened))
                .foregroundStyle(.secondary).font(.callout)
            }
            Spacer()
            Button {
              store.pendingPlay = url
            } label: {
              Label("在琴上播放", systemImage: "play.fill")
            }.disabled(!store.online || store.working)
            Button {
              NSWorkspace.shared.activateFileViewerSelecting([url])
            } label: {
              Image(systemName: "magnifyingglass")
            }.buttonStyle(.plain).help("在访达中显示")
          }.padding(.vertical, 12)
          Divider()
        }
      }
    }
  }

  var bottomBar: some View {
    HStack(spacing: 12) {
      if store.downloading {
        ProgressView().controlSize(.small)
        Text("正在下载并校验用户录音，请保持 USB 连接。")
        Spacer()
      } else if store.recording {
        Circle().fill(.red).frame(width: 10, height: 10)
        Text(String(format: "%02d:%02d", store.elapsed / 60, store.elapsed % 60)).monospacedDigit()
        Text(store.notes > 0 ? "已接收 \(store.notes) 个音符" : "等待琴键输入…").foregroundStyle(.secondary)
        Spacer()
        Button("停止并保存") { store.finish() }.keyboardShortcut(.escape)
      } else if let playing = store.playing {
        Image(systemName: "speaker.wave.2.fill").foregroundStyle(.blue)
        Text(playing.lastPathComponent).lineLimit(1)
        ProgressView(value: store.fraction).frame(maxWidth: 200)
        Spacer()
        Button("停止播放") { store.finish() }.keyboardShortcut(.escape)
      } else {
        Image(systemName: "waveform").foregroundStyle(.secondary)
        Text("实时录制会把收到的音符保存到 Mac。").foregroundStyle(.secondary).lineLimit(2)
        Spacer()
        Button {
          store.record()
        } label: {
          Label(
            store.hasTake ? "重新保存" : "录制 MIDI",
            systemImage: store.hasTake ? "arrow.down.doc" : "record.circle")
        }.buttonStyle(.borderedProminent).controlSize(.large).disabled(
          (!store.online && !store.hasTake) || store.working)
      }
    }.padding(.horizontal, 26).frame(height: 68).background(.bar)
  }
  var helpText: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("使用琴曲传输").font(.headline)
      Text("连接琴的 USB TO HOST 端口，停止录音和播放，再点刷新。浏览目录结束后，应用会释放文件连接。")
      Text("点「录制 MIDI」，在琴上弹奏，完成后点「停止并保存」。仅接收琴实际发出的 MIDI 消息。")
      Text("将 MIDI 文件拖入窗口，在本机曲库选择「在琴上播放」。播放期间请勿断开 USB。")
      Text("在「琴内曲目」点「下载原件」，可复制 USERSONG00.MID 到本机曲库。下载期间请保持 USB 连接。")
    }.frame(width: 288, alignment: .leading).fixedSize(horizontal: false, vertical: true).padding(
      20)
  }
}

struct FileTile: View {
  let color: Color
  let symbol: String
  var body: some View {
    Image(systemName: symbol).font(.system(size: 18, weight: .medium)).foregroundStyle(color)
      .frame(width: 42, height: 42).background(
        color.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
  }
}
