# Piano Transfer · 琴曲传输

仓库中的 WAV 文件使用 Git LFS 管理。克隆后如需完整 WAV，请安装 Git LFS，在仓库目录执行 `git lfs pull`。MIDI、MP3 和网页试听资源已直接包含在 Git 仓库中。

## Bassroom · 贝斯录音试听

用浏览器打开 [index.html](index.html) 即可离线试听。将 `index.html`、`studio/`、`v1/`、`v2/`、`v3/`、`v4/` 和 `v4_1/` 放在同一目录，才能同时使用网页、音频和下载菜单。

网页默认选择 V4_1 无进拍和清晰指弹。V4_1 去掉了 V4 的空白预备小节和第 1、2 小节的 5 个音。新版第 1 小节对应 V4 第 3 小节，导入乐队工程时可直接将文件开头对齐该小节的第一拍。首音 F1 保留原演奏约 14 毫秒的起音偏移。全曲 135 BPM、794 个音符，时长约 3 分 45.836 秒。

V4 只删除了第 8 小节的一次 C2（14.886 到 15.025 秒），其余 799 个音符的时间、音高和力度均保持不变。[试听第 8 小节前后](v4/Bar-8.mp3)。

按 Z、X、C 可在同一选区依次试听原声立式、温暖指弹和清晰指弹。也可直接听[约 28 秒的三种音色对比](v3/Compare.mp3)。原声立式使用 Upright Jazz Bass，温暖指弹使用 Fingerstyle Electric Bass，清晰指弹使用 Mac 通用音色库的指弹电贝斯。音频导出响度约为 −18 LUFS。

| 版本 | MIDI | WAV | MP3 |
| --- | --- | --- | --- |
| V4_1 无进拍 · 清晰指弹 | [电贝斯](v4_1/Bass-Electric.mid) | [WAV](v4_1/Bass-Defined.wav) | [MP3](v4_1/Bass-Defined.mp3) |
| V4_1 无进拍 · 温暖指弹 | [电贝斯](v4_1/Bass-Electric.mid) | [WAV](v4_1/Bass-Warm.wav) | [MP3](v4_1/Bass-Warm.mp3) |
| V4_1 无进拍 · 原声立式 | [原声贝斯](v4_1/Bass-135.mid) | [WAV](v4_1/Bass-135.wav) | [MP3](v4_1/Bass-135.mp3) |
| V4 修订 · 清晰指弹 | [电贝斯](v4/Bass-Electric.mid) | [WAV](v4/Bass-Defined.wav) | [MP3](v4/Bass-Defined.mp3) |
| V4 修订 · 温暖指弹 | [电贝斯](v4/Bass-Electric.mid) | [WAV](v4/Bass-Warm.wav) | [MP3](v4/Bass-Warm.mp3) |
| V4 修订 · 原声立式 | [原声贝斯](v4/Bass-135.mid) | [WAV](v4/Bass-135.wav) | [MP3](v4/Bass-135.mp3) |
| 原始演奏 | [USERSONG00.MID](v1/USERSONG00.MID) | [Bass.wav](v1/Bass.wav) | [Bass.mp3](v1/Bass.mp3) |
| 节奏微调 | [Bass-135.mid](v2/Bass-135.mid) | [Bass-135.wav](v2/Bass-135.wav) | [Bass-135.mp3](v2/Bass-135.mp3) |
| 微调节奏 · 温暖指弹 | [电贝斯](v3/Bass-Electric.mid) | [WAV](v3/Bass-Warm.wav) | [MP3](v3/Bass-Warm.mp3) |
| 微调节奏 · 清晰指弹 | [电贝斯](v3/Bass-Electric.mid) | [WAV](v3/Bass-Defined.wav) | [MP3](v3/Bass-Defined.mp3) |
| 原始节奏 · 温暖指弹 | [电贝斯](v3/original-timing/Bass-Electric.mid) | [WAV](v3/original-timing/Bass-Warm.wav) | [MP3](v3/original-timing/Bass-Warm.mp3) |
| 原始节奏 · 清晰指弹 | [电贝斯](v3/original-timing/Bass-Electric.mid) | [WAV](v3/original-timing/Bass-Defined.wav) | [MP3](v3/original-timing/Bass-Defined.mp3) |

V3 目录存放两种电贝斯音色。两种指弹音频共用相应节奏的电贝斯 MIDI 文件，只有音色编号与原文件不同。MIDI 播放时使用接收端的音源。需要保留试听音色时，请下载 WAV 或 MP3。

点波形定位，拖动高亮窗口浏览其他段落。在钢琴卷帘拖选范围会立即循环播放，拖动边缘调整范围。按空格播放或暂停，按 1、2、4、5 分别切换 V1、V2、V4、V4_1，按 M 开关节拍器，按 Esc 取消选区。关闭 1/8 吸附可以自由选择时间。V1、V2 和 V4 有一个预备小节，V4_1 从第 1 小节直接开始。

V1 原件的 MIDI 速度标签为 120 BPM，首音在 2.000 秒。V2 按实际演奏的 135 BPM 重新换算时间，首音在 1.778 秒。对齐其他轨道时以首音为准。节奏微调采用八分音符网格，按连续起音间距匹配拍点，将起音向网格移动 65%，单个音符最多移动 72 毫秒。长音衔接处跟随下一次起音调整松键时间。两版保留相同的音高、力度、演奏顺序和 Yamaha 音色设置。

其他本地 MIDI 文件可拖入网页，使用合成音色预听音高、力度和时值，不还原多乐器音色、踏板或效果器。三种音色切换仅适用于这首曲目的内置版本。导入支持标准 MIDI 0/1、PPQ 时基、最多 2 MB、10 分钟和 12,000 个音符。变速或特殊拍号使用时间轴显示。文件仅在本机处理。解析器使用 [midi-file 1.2.4](studio/midi-file-LICENSE.md)。

## macOS 原生应用

面向 Yamaha P-125 的 macOS 原生工具。界面使用 SwiftUI，通信通过 CoreMIDI。应用无需 Wine，可在没有网络时运行。

**支持只读下载 P-125 的用户录音原件。** 可浏览 Flash Memory 和 USER FILES 下的文件名及大小。当前只下载 `USER FILES/USERSONG00.MID`，不写入琴内闪存。实时录制和播放走的是 MIDI 演奏通道。

## 使用方法

打开 `~/Applications/Piano Transfer.app`。将琴的 USB TO HOST 接到 Mac，开机并停止播放、录音或其他文件传输，然后点刷新。应用在读完目录后释放连接。

- **琴内曲目** 点用户录音旁的「下载原件」。传输完成后自动切换到本机曲库。同名文件会添加编号，已保存的录音不会被替换。
- **录制 MIDI** 接收实时演奏的音符和踏板等通道消息。点「停止并保存」生成格式 0 的 MIDI 文件，自动切换到本机曲库。没有收到任何音符时不会生成空文件。播放琴内录音不一定会输出可录制的音符。
- **本机曲库** 位于 `~/Music/Piano Transfer/`。拖入文件或按 ⌘O 导入。应用会复制有效的标准 MIDI 文件，遇到重名会添加编号。支持格式 0 和 1，当前限制为每个文件不超过 900 KiB。
- **在琴上播放** 按文件的速度变化向琴发送实时音符与部分控制消息。请先调低琴的音量。确认后才会播放，按 Esc 可以停止。不会发送文件里的 SysEx 消息，也不会将歌曲保存到琴内。暂不支持 SMPTE 时间码。

如果文件连接被占用，先正常退出其他正在传输文件的程序。请在确认琴没有进行保存或传输后重试。不要在传输中拔线。

## 构建及测试

需要 macOS 14 或更新版本以及 Xcode Command Line Tools。脚本为当前处理器架构生成本地签名的应用，不包含第三方依赖。此构建未做 Apple 公证。

```sh
./build-app.sh     # 生成 build/Piano Transfer.app
./p125 test        # 文件解析、会话清理、曲库保护和虚拟 MIDI 回环
./p125 check       # 真琴身份与文件服务检查
./p125 list        # 真琴目录，只读
./p125 download    # 复制用户录音到 ~/Music/Piano Transfer/
```

`test` 使用两个临时的 CoreMIDI 虚拟端口验证收发，不向真实设备发送音符。目录测试使用 P-125 的实测应答。录制器按毫秒保存时间，文件播放解析节拍和变速事件。程序只选择同一台 Yamaha Digital Piano 下的在线输入和输出，并在发现多组设备时停止。

## 下载校验

控制消息和数据块使用不同的 SysEx 前缀。程序核对目录、文件头、分块序号、长度和校验和，收到传输结束确认后检查标准 MIDI 结构。写入本机时保留原始字节，并回读文件做比对。下载中断时会尝试释放琴的文件连接。已在 P-125 实机上验证用户录音下载，其他型号尚未测试。

参考 [P-125 使用说明书](https://data.yamaha.com/files/download/other_assets/5/1213975/p125_p121_zh_om_a0.pdf#page=24)、[MIDI Reference](https://data.yamaha.com/files/download/other_assets/2/1209032/p125_p121_en_mr_a0.pdf#page=5) 和 [Yamaha 文件服务 SysEx 记录](https://sandsoftwaresound.net/hidden-arranger-smarts-file-system-sysex/)。
