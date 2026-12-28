import SwiftUI
import PaperCore
import UniformTypeIdentifiers

struct PodcastScreen: View {
    @ObservedObject var store: AppStore
    @ObservedObject var library: PodcastLibrary
    @State private var adding = false
    @State private var confirmRemoval = false
    @State private var jump: PodcastJump?
    @AppStorage("podcastFontSize") private var size: Double = 17
    @AppStorage("podcastFollowSentence") private var followPlayback = true

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Button { store.layout.sidebarVisible.toggle() } label: { Image(systemName: "sidebar.left") }
                    .buttonStyle(ReadingButtonStyle()).help("显示或收起侧栏")
                Text("播客精听").font(.system(size: 23, weight: .medium, design: .serif))
                Spacer()
                if let episode = library.current {
                    Menu {
                        ForEach(library.episodes) { item in
                            Button {
                                store.clearSelection()
                                library.select(item.id)
                            } label: {
                                if item.id == episode.id { Label(item.source.title, systemImage: "checkmark") }
                                else { Text(item.source.title) }
                            }
                        }
                    } label: { Label("我的播客", systemImage: "list.bullet") }
                        .fixedSize().disabled(library.busy)
                    Button { adding.toggle() } label: { Label("导入单集", systemImage: "plus") }
                        .buttonStyle(.bordered).disabled(library.busy)
                    Menu {
                        Link("在 Apple 播客中打开", destination: episode.source.pageURL)
                        Button("导出文章…") { export(episode) }.disabled(!episode.hasText && episode.captions.isEmpty)
                        Divider()
                        Button("移除本机副本…", role: .destructive) { confirmRemoval = true }.disabled(library.busy)
                    } label: { Image(systemName: "ellipsis.circle") }
                        .menuStyle(.borderlessButton).fixedSize().help("单集选项")
                }
            }
            if !library.importing && (adding || library.current == nil) { linkEntry }
            if library.busy {
                HStack {
                    if library.fraction == 0 { ProgressView().controlSize(.small) }
                    Text(library.status).font(.system(size: 12))
                    if library.importing && library.current != nil {
                        Text("下方仍是上一集").font(.system(size: 12)).foregroundStyle(Palette.muted)
                    }
                    if library.fraction > 0 { ProgressView(value: library.fraction).frame(maxWidth: 200) }
                    Spacer()
                    Button("取消") { library.cancel() }.controlSize(.small)
                }
            }
            if let message = library.message {
                HStack {
                    Text(message).font(.system(size: 12)).foregroundStyle(Palette.orange).textSelection(.enabled)
                    Spacer()
                    Button("关闭") { library.message = nil }.controlSize(.small)
                }
            }
            if let episode = library.current {
                VStack(alignment: .leading, spacing: 8) {
                    Text(episode.source.show).font(.system(size: 12, weight: .medium)).foregroundStyle(Palette.green).lineLimit(1)
                    Text(episode.source.title).font(.system(size: 21, weight: .semibold, design: .serif))
                        .lineLimit(3).textSelection(.enabled).help(episode.source.title)
                    PodcastControls(playback: library.playback, store: store)
                    articleBar(episode)
                }
                if episode.hasText || !episode.captions.isEmpty {
                    let document = PodcastDocument(blocks: episode.article(useCaptions: library.useCaptions))
                    TextReader(text: document.text, store: store, fontSize: size, search: "", podcast: document,
                               jump: jump, followPlayback: followPlayback)
                        .id(episode.id + String(library.useCaptions))
                        .background(.white.opacity(0.82), in: RoundedRectangle(cornerRadius: 14))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Palette.line))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .accessibilityIdentifier("podcast.article")
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("转录后会逐句高亮。点时间回听原声，选中英文即可翻译、收藏生词。")
                                .font(.system(size: 13)).foregroundStyle(Palette.muted)
                            ForEach(episode.parts.filter { $0.heading != nil }) { item in
                                Button { play(item.start) } label: {
                                    HStack(alignment: .top, spacing: 16) {
                                        Text(PodcastArticle.clock(item.start)).monospacedDigit().foregroundStyle(Palette.green)
                                        Text(item.heading ?? "").multilineTextAlignment(.leading)
                                        Spacer()
                                    }.frame(maxWidth: .infinity)
                                }.buttonStyle(ReadingButtonStyle())
                            }
                        }.padding(22).frame(maxWidth: .infinity, alignment: .leading)
                    }.background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 14))
                }
            } else {
                Spacer()
            }
        }
        .padding(.horizontal, 26).padding(.top, 24).padding(.bottom, 22)
        .onAppear { library.preparePlayer() }
        .onChange(of: library.importing) { _, importing in
            if !importing { adding = !library.link.isEmpty && library.message != nil }
        }
        .onChange(of: library.selectedID) { _, _ in
            jump = nil
            store.clearSelection()
        }
        .onChange(of: library.useCaptions) { _, _ in store.clearSelection() }
        .confirmationDialog("移除这集在 PaperLingo 中的音频和文章？", isPresented: $confirmRemoval, titleVisibility: .visible) {
            Button("移到废纸篓", role: .destructive) { library.removeCurrent() }
            Button("取消", role: .cancel) {}
        }
    }

    private var linkEntry: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Apple 播客单集链接").font(.system(size: 14, weight: .semibold))
            HStack {
                TextField("https://podcasts.apple.com/…?i=…", text: $library.link)
                    .textFieldStyle(.roundedBorder).controlSize(.large).onSubmit { importEpisode() }
                Button("导入单集") { importEpisode() }.buttonStyle(PrimaryButton())
                    .disabled(library.link.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }.disabled(library.busy)
            Text("优先读取这集在 Apple 播客里已下载的音频和字幕，缺少音频时下载公开原声。导入后可选择 OpenAI 转录。")
                .font(.system(size: 12)).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
        }
        .padding(20).background(.white.opacity(0.8), in: RoundedRectangle(cornerRadius: 14))
    }

    private func importEpisode() {
        guard !library.busy else { return }
        adding = false
        library.importLink(library.link)
    }

    @ViewBuilder private func articleBar(_ episode: PodcastEpisode) -> some View {
        HStack(spacing: 9) {
            Menu {
                ForEach(episode.parts) { part in
                    Button(PodcastArticle.clock(part.start) + "   " + (part.heading ?? "回听片段")) { play(part.start) }
                }
            } label: { Label("章节", systemImage: "list.bullet.indent") }.fixedSize()
            if episode.hasText || !episode.captions.isEmpty {
                if episode.hasText && !episode.captions.isEmpty {
                    Picker("文字来源", selection: $library.useCaptions) {
                        Text("OpenAI").tag(false)
                        Text("本机字幕").tag(true)
                    }.pickerStyle(.segmented).labelsHidden().frame(width: 142)
                } else {
                    Text(episode.hasText ? "OpenAI 转录" : "本机字幕").foregroundStyle(Palette.muted)
                }
                Toggle(isOn: $followPlayback) {
                    Label("跟随", systemImage: "text.line.first.and.arrowtriangle.forward")
                }.toggleStyle(.button).tint(Palette.green).fixedSize()
                    .help("跟随播放自动滚动。手动滚动后，点定位按钮恢复跟随。")
                    .accessibilityIdentifier("podcast.follow")
                Button { jump = PodcastJump(time: library.playback.position) } label: {
                    Image(systemName: "scope")
                }.help("定位到正在播放的句子").accessibilityIdentifier("podcast.locate")
                ControlGroup {
                    Button { size = max(13, size - 1) } label: { Image(systemName: "textformat.size.smaller") }
                    Button { size = min(28, size + 1) } label: { Image(systemName: "textformat.size.larger") }
                }.fixedSize()
            }
            Spacer()
            if episode.hasText && !library.useCaptions {
                if library.aligning {
                    let count = episode.parts.filter { !($0.transcript ?? "").isEmpty }.count
                    Button { library.pauseAlignment() } label: {
                        Label("对齐中 \(count - episode.pendingTiming.count)/\(count)", systemImage: "pause.circle")
                    }.buttonStyle(.plain).foregroundStyle(Palette.green)
                        .help("本机按原声逐句校时，待处理的时间为估算值。点击暂停对齐。")
                } else if episode.pendingTiming.isEmpty {
                    Label("逐句同步", systemImage: "waveform").foregroundStyle(Palette.green)
                        .help("已按原声对齐。点每句左侧的时间从该句播放。")
                } else if library.canAlign {
                    Button("校准时间") { library.alignSentences(resume: true) }
                        .help(library.alignmentIssue ?? "部分时间为估算值，点击在本机对齐原声，无需再次转录。")
                } else {
                    Text("估算时间").foregroundStyle(Palette.muted)
                        .help("未安装本地英文对齐模型。安装后打开单集即可自动校准。")
                }
            }
            if !episode.finished && !library.busy {
                Button(episode.hasText ? "继续转录" : "转录为文章") { library.transcribe() }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                    .accessibilityIdentifier("podcast.transcribe")
            }
        }.font(.system(size: 12))
        if !episode.finished && !library.busy {
            Text("转录将分段音频和节目、章节标题发给 OpenAI · \(OpenAIClient.transcriptionModel) · 按 API 用量计费")
                .font(.system(size: 11)).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func play(_ time: Double) {
        store.audio.stop()
        library.playback.seek(time)
        library.playback.play()
        jump = PodcastJump(time: time)
    }

    private func export(_ episode: PodcastEpisode) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = episode.source.title.replacingOccurrences(of: "/", with: "-") + ".md"
        guard panel.runModal() == .OK, let destination = panel.url else { return }
        let blocks = episode.article(useCaptions: library.useCaptions)
        let title = ["# " + episode.source.title, episode.source.show, episode.source.pageURL.absoluteString,
                     library.useCaptions ? "Apple 播客本机字幕" : "OpenAI · \(OpenAIClient.transcriptionModel) · \(episode.completed)/\(episode.parts.count)"]
        let body = blocks.flatMap { part in
            ["## " + PodcastArticle.clock(part.start) + "  " + (part.heading ?? "")] + part.paragraphs
        }
        do { try (title + body).joined(separator: "\n\n").write(to: destination, atomically: true, encoding: .utf8) }
        catch { library.message = error.localizedDescription }
    }
}

private struct PodcastControls: View {
    @ObservedObject var playback: PodcastPlayback
    let store: AppStore
    @State private var dragged: Double?
    var body: some View {
        HStack(spacing: 10) {
            Button { playback.seek(playback.position - 15) } label: { Image(systemName: "gobackward.15") }.help("后退 15 秒")
            Button {
                if playback.playing { playback.pause() }
                else { store.audio.stop(); playback.play() }
            } label: {
                Image(systemName: playback.playing ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 34)).foregroundStyle(Palette.green)
            }.help(playback.playing ? "暂停" : "播放").accessibilityIdentifier("podcast.play")
            Button { playback.seek(playback.position + 15) } label: { Image(systemName: "goforward.15") }.help("前进 15 秒")
            Text(PodcastArticle.clock(dragged ?? playback.position)).monospacedDigit().fixedSize()
            Slider(value: Binding(get: { dragged ?? playback.position }, set: { dragged = $0 }),
                   in: 0...max(1, playback.duration), onEditingChanged: { editing in
                if !editing, let value = dragged { playback.seek(value); dragged = nil }
            }).accessibilityLabel("播放位置")
            Text(PodcastArticle.clock(playback.duration)).monospacedDigit().fixedSize()
            Picker("倍速", selection: $playback.speed) {
                ForEach([0.75, 1, 1.25, 1.5, 1.75, 2] as [Float], id: \.self) { speed in
                    Text(String(format: "%g×", speed)).tag(speed)
                }
            }.labelsHidden().frame(width: 75)
        }.font(.system(size: 13)).buttonStyle(.plain).padding(.horizontal, 14).padding(.vertical, 10)
            .background(Palette.pale, in: RoundedRectangle(cornerRadius: 12))
        if let issue = playback.issue { Text(issue).font(.system(size: 12)).foregroundStyle(Palette.orange) }
    }
}
