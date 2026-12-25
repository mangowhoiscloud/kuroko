import AppKit
import SwiftUI
import WebKit

// Kuroko (黒子) — Capture-Invisible macOS Live Chat HUD for OBS & Streamers
// Built on Rikugan's stealth NSPanel architecture:
//   - NSWindow.sharingType = .none + hasShadow = false + title = ""
//   - Instant live Exposure <-> Stealth toggle via full CGWindowID panel recreation
//     (ensures active OBS ScreenCaptureKit SCStream sessions drop previously-exposed surfaces immediately)
//   - Non-activating floating NSPanel across all Spaces and full-screen apps

private let safariUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"
private let stateFilePath = "/tmp/kuroko_hud_state.json"
private let channelDefaultsKey = "kuroko.channelID"

struct ReplayChatMessage: Decodable, Identifiable, Equatable {
    let id: Int
    let timestamp: String
    let author: String
    let color: String
    let message: String
}

struct ReplayChatPayload: Decodable {
    let sourceVideoId: String
    let sourceTitle: String
    let messages: [ReplayChatMessage]
}

private enum KurokoPalette {
    static let panelBg = Color(red: 0.043, green: 0.067, blue: 0.125)        // #0B1120
    static let slotBg = Color(red: 0.067, green: 0.102, blue: 0.180)         // #111A2E
    static let cyan = Color(red: 0.220, green: 0.741, blue: 0.973)           // #38BDF8
    static let ice = Color(red: 0.729, green: 0.902, blue: 0.992)            // #BAE6FD
    static let violet = Color(red: 0.659, green: 0.333, blue: 0.969)         // #A855F7
    static let emerald = Color(red: 0.204, green: 0.827, blue: 0.600)        // #34D399
    static let amber = Color(red: 0.984, green: 0.749, blue: 0.141)          // #FBBF24
    static let coral = Color(red: 0.973, green: 0.443, blue: 0.443)          // #F87171
    static let muted = Color(red: 0.580, green: 0.639, blue: 0.722)          // #94A3B8
}

private func colorFromHex(_ hex: String) -> Color {
    let clean = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
    guard clean.count == 6, let val = UInt64(clean, radix: 16) else {
        return KurokoPalette.cyan
    }
    let r = Double((val >> 16) & 0xFF) / 255.0
    let g = Double((val >> 8) & 0xFF) / 255.0
    let b = Double(val & 0xFF) / 255.0
    return Color(red: r, green: g, blue: b)
}

final class StealthChatPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private final class DragNSView: NSView {
    override var mouseDownCanMoveWindow: Bool { true }
    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }
}

private struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { DragNSView() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

private final class ResizeGripNSView: NSView {
    private var startMouse: NSPoint = .zero
    private var startFrame: NSRect = .zero

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
    }

    override func mouseDown(with event: NSEvent) {
        guard let win = window else { return }
        startMouse = NSEvent.mouseLocation
        startFrame = win.frame
    }

    override func mouseDragged(with event: NSEvent) {
        guard let win = window else { return }
        let cur = NSEvent.mouseLocation
        let dx = cur.x - startMouse.x
        let dy = cur.y - startMouse.y
        let newW = min(max(startFrame.width + dx, win.minSize.width), win.maxSize.width)
        let newH = min(max(startFrame.height - dy, win.minSize.height), win.maxSize.height)
        let topY = startFrame.maxY
        let nextFrame = NSRect(
            x: startFrame.origin.x,
            y: round(topY - newH),
            width: round(newW),
            height: round(newH)
        )
        win.setFrame(nextFrame, display: true, animate: false)
    }
}

private struct WindowResizeGrip: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { ResizeGripNSView() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

final class KurokoStore: ObservableObject {
    @Published var statusText: String = "방송 확인 중..."
    @Published var isLive: Bool = false
    @Published var isReplayMode: Bool = false
    @Published var videoID: String = ""
    @Published var translucent: Bool = true
    @Published var clickThrough: Bool = false
    @Published var captureExposed: Bool = false
    @Published var minimized: Bool = false
    @Published var reloadToken: Int = 0
    @Published var replayMessages: [ReplayChatMessage] = []

    let channelID: String
    let forcedVideoID: String?
    let replayFilePath: String?
    let startInReplay: Bool
    var onPanelSync: (KurokoStore) -> Void = { _ in }
    var onQuit: () -> Void = {}

    private var pollTimer: Timer?
    private var replayTimer: Timer?
    private var allReplayMessages: [ReplayChatMessage] = []
    private var replayCursor: Int = 0
    private var replayDisplayId: Int = 1

    init(channelID: String, forcedVideoID: String?, replayFilePath: String?, startInReplay: Bool, captureExposed: Bool = false) {
        self.channelID = channelID
        self.forcedVideoID = forcedVideoID
        self.replayFilePath = replayFilePath
        self.startInReplay = startInReplay
        self.captureExposed = captureExposed
    }

    func toggleCaptureExposed() {
        captureExposed.toggle()
        onPanelSync(self)
    }

    func toggleReplayMode() {
        if isReplayMode {
            stopReplayTimer()
            isReplayMode = false
            refreshNow()
        } else {
            startReplayFeed()
        }
    }

    func start() {
        if startInReplay {
            startReplayFeed()
            return
        }
        if let vid = forcedVideoID, !vid.isEmpty {
            DispatchQueue.main.async {
                self.videoID = vid
                self.isLive = true
                self.isReplayMode = false
                self.statusText = "LIVE"
                self.reloadToken += 1
            }
            return
        }
        if channelID.isEmpty {
            if replayFilePath != nil {
                startReplayFeed()
            } else {
                DispatchQueue.main.async {
                    self.statusText = "채널 미설정"
                }
            }
            return
        }
        detectLiveStream()
    }

    func refreshNow() {
        pollTimer?.invalidate()
        pollTimer = nil
        if isReplayMode {
            startReplayFeed()
            return
        }
        if let vid = forcedVideoID, !vid.isEmpty {
            DispatchQueue.main.async {
                self.videoID = vid
                self.isLive = true
                self.statusText = "LIVE"
                self.reloadToken += 1
            }
            return
        }
        guard !channelID.isEmpty else {
            DispatchQueue.main.async {
                self.statusText = "채널 미설정"
            }
            return
        }
        DispatchQueue.main.async {
            self.statusText = "방송 확인 중..."
        }
        detectLiveStream()
    }

    func startReplayFeed() {
        pollTimer?.invalidate()
        pollTimer = nil
        stopReplayTimer()

        guard let path = replayFilePath,
              let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
              let payload = try? JSONDecoder().decode(ReplayChatPayload.self, from: data),
              !payload.messages.isEmpty else {
            DispatchQueue.main.async {
                self.isReplayMode = false
                self.statusText = "리플레이 없음"
            }
            return
        }

        allReplayMessages = payload.messages
        replayDisplayId = 1

        let seedCount = min(10, allReplayMessages.count)
        var initial: [ReplayChatMessage] = []
        for i in 0..<seedCount {
            let m = allReplayMessages[i]
            initial.append(ReplayChatMessage(id: replayDisplayId, timestamp: m.timestamp, author: m.author, color: m.color, message: m.message))
            replayDisplayId += 1
        }
        replayCursor = seedCount % allReplayMessages.count

        DispatchQueue.main.async {
            self.isLive = false
            self.isReplayMode = true
            self.statusText = "리플레이"
            self.replayMessages = initial
            self.replayTimer = Timer.scheduledTimer(withTimeInterval: 1.8, repeats: true) { [weak self] _ in
                self?.appendNextReplayMessage()
            }
        }
    }

    private func appendNextReplayMessage() {
        guard !allReplayMessages.isEmpty else { return }
        let src = allReplayMessages[replayCursor]
        replayCursor = (replayCursor + 1) % allReplayMessages.count
        let item = ReplayChatMessage(
            id: replayDisplayId,
            timestamp: src.timestamp,
            author: src.author,
            color: src.color,
            message: src.message
        )
        replayDisplayId += 1
        replayMessages.append(item)
        if replayMessages.count > 60 {
            replayMessages.removeFirst()
        }
    }

    private func stopReplayTimer() {
        replayTimer?.invalidate()
        replayTimer = nil
    }

    private func detectLiveStream() {
        guard let url = URL(string: "https://www.youtube.com/channel/\(channelID)/live") else { return }
        var req = URLRequest(url: url)
        req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        req.timeoutInterval = 10
        req.setValue(safariUserAgent, forHTTPHeaderField: "User-Agent")

        URLSession.shared.dataTask(with: req) { [weak self] data, _, _ in
            guard let self else { return }
            let html = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            let id = Self.extractLiveVideoID(from: html)

            DispatchQueue.main.async {
                if let id {
                    self.stopReplayTimer()
                    self.isReplayMode = false
                    self.videoID = id
                    self.isLive = true
                    self.statusText = "LIVE"
                    self.reloadToken += 1
                } else {
                    self.isLive = false
                    self.statusText = "대기 중"
                    self.scheduleRetry()
                }
            }
        }.resume()
    }

    private func scheduleRetry() {
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 15, repeats: false) { [weak self] _ in
            self?.detectLiveStream()
        }
    }

    private static func extractLiveVideoID(from html: String) -> String? {
        let marker = #"rel="canonical" href="https://www.youtube.com/watch?v="#
        if let range = html.range(of: marker) {
            let candidate = String(html[range.upperBound...].prefix(11))
            if isValidVideoID(candidate) {
                return candidate
            }
        }
        return nil
    }

    private static func isValidVideoID(_ id: String) -> Bool {
        id.count == 11 && id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }
    }
}

private struct LiveChatWebView: NSViewRepresentable {
    let videoID: String
    let channelConfigured: Bool
    let reloadToken: Int

    final class Coordinator: NSObject, WKNavigationDelegate {
        var lastLoadedKey: String = ""
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let css = """
        html, body, yt-live-chat-app, yt-live-chat-renderer, #item-scroller, #contents, #chat {
            background: transparent !important;
            background-color: transparent !important;
        }
        yt-live-chat-header-renderer,
        #input-panel,
        yt-live-chat-message-input-renderer,
        #panel-pages,
        yt-live-chat-viewer-engagement-message-renderer,
        yt-live-chat-restricted-participation-renderer,
        #action-panel,
        #reaction-control-panel {
            display: none !important;
        }
        yt-live-chat-text-message-renderer {
            font-size: 14px !important;
            line-height: 1.45 !important;
            padding: 5px 10px !important;
        }
        #author-name {
            color: #7dd3fc !important;
            font-weight: 600 !important;
        }
        #message {
            color: #f8fafc !important;
        }
        body {
            margin: 0 !important;
            overflow-x: hidden !important;
        }
        """
        let js = """
        (() => {
            const applyStyle = () => {
                if (document.getElementById('kuroko-yt-chat-style')) return;
                const s = document.createElement('style');
                s.id = 'kuroko-yt-chat-style';
                s.textContent = \(Self.jsStringLiteral(css));
                (document.head || document.documentElement).appendChild(s);
            };
            applyStyle();
            new MutationObserver(applyStyle).observe(document.documentElement, { childList: true, subtree: true });
        })();
        """
        config.userContentController.addUserScript(
            WKUserScript(source: js, injectionTime: .atDocumentEnd, forMainFrameOnly: false)
        )
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.customUserAgent = safariUserAgent
        webView.appearance = NSAppearance(named: .darkAqua)
        webView.setValue(false, forKey: "drawsBackground")
        webView.allowsMagnification = false
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        let loadKey = "\(videoID)#\(channelConfigured)#\(reloadToken)"
        guard context.coordinator.lastLoadedKey != loadKey else { return }
        context.coordinator.lastLoadedKey = loadKey

        if videoID.isEmpty {
            let bodyMsg = channelConfigured
                ? "YouTube 라이브 방송을 확인하는 중입니다...<br><span style='font-size:11px;opacity:0.7;'>송출이 시작되면 채팅이 자동 연결됩니다</span>"
                : "실행 시 --channel UC... 또는 --video ID 옵션을 지정하세요.<br><span style='font-size:11px;opacity:0.7;'>상단 배지를 누르면 샘플 리플레이로 바로 테스트할 수 있습니다</span>"
            let waitingHTML = """
            <!doctype html>
            <html>
            <body style="margin:0;height:100vh;display:flex;align-items:center;justify-content:center;background:transparent;color:#94a3b8;font:500 13px -apple-system,BlinkMacSystemFont,sans-serif;text-align:center;padding:16px;box-sizing:border-box;line-height:1.6;">
              <div>\(bodyMsg)</div>
            </body>
            </html>
            """
            webView.loadHTMLString(waitingHTML, baseURL: nil)
            return
        }

        if let url = URL(string: "https://www.youtube.com/live_chat?is_popout=1&v=\(videoID)&dark_theme=1") {
            webView.load(URLRequest(url: url))
        }
    }

    private static func jsStringLiteral(_ str: String) -> String {
        if let data = try? JSONSerialization.data(withJSONObject: [str]),
           let json = String(data: data, encoding: .utf8),
           json.count >= 2 {
            return String(json.dropFirst().dropLast())
        }
        return "\"\""
    }
}

private struct ReplayChatFeedView: View {
    let messages: [ReplayChatMessage]

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: true) {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(messages) { item in
                        HStack(alignment: .top, spacing: 8) {
                            Circle()
                                .fill(colorFromHex(item.color).opacity(0.85))
                                .frame(width: 22, height: 22)
                                .overlay(
                                    Text(String(item.author.replacingOccurrences(of: "@", with: "").prefix(1)).uppercased())
                                        .font(.system(size: 10.5, weight: .bold))
                                        .foregroundStyle(Color(red: 0.03, green: 0.05, blue: 0.09))
                                )
                                .padding(.top, 1)

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(item.author)
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(colorFromHex(item.color))
                                    if !item.timestamp.isEmpty {
                                        Text(item.timestamp)
                                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                                            .foregroundStyle(KurokoPalette.muted.opacity(0.75))
                                    }
                                }
                                Text(item.message)
                                    .font(.system(size: 13.5, weight: .regular))
                                    .foregroundStyle(Color.white.opacity(0.95))
                                    .lineSpacing(2.5)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .id(item.id)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 8)
            }
            .onChange(of: messages.last?.id) { _, lastId in
                if let lastId {
                    withAnimation(.easeOut(duration: 0.22)) {
                        proxy.scrollTo(lastId, anchor: .bottom)
                    }
                }
            }
            .onAppear {
                if let lastId = messages.last?.id {
                    proxy.scrollTo(lastId, anchor: .bottom)
                }
            }
        }
    }
}

struct KurokoHUDView: View {
    @ObservedObject var store: KurokoStore

    private var surfaceOpacity: Double {
        store.translucent ? 0.72 : 0.94
    }

    private var borderGradient: LinearGradient {
        if store.captureExposed {
            return LinearGradient(
                colors: [
                    KurokoPalette.coral.opacity(0.92),
                    KurokoPalette.amber.opacity(0.65),
                    KurokoPalette.coral.opacity(0.55)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        return LinearGradient(
            colors: [
                KurokoPalette.cyan.opacity(0.82),
                KurokoPalette.violet.opacity(0.50),
                KurokoPalette.ice.opacity(0.40)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                WindowDragArea()
                HStack(spacing: 6) {
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(KurokoPalette.muted.opacity(0.85))
                        .help("드래그해서 창 이동")

                    Circle()
                        .fill(store.isLive ? KurokoPalette.emerald : (store.isReplayMode ? KurokoPalette.violet : KurokoPalette.amber))
                        .frame(width: 7, height: 7)

                    Text("KUROKO")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(KurokoPalette.ice)
                        .tracking(1.1)

                    Button(action: { store.toggleReplayMode() }) {
                        Text(store.statusText)
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(
                                store.isLive
                                    ? KurokoPalette.emerald
                                    : (store.isReplayMode ? Color(red: 0.867, green: 0.839, blue: 0.996) : KurokoPalette.amber)
                            )
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                (store.isLive
                                    ? KurokoPalette.emerald
                                    : (store.isReplayMode ? KurokoPalette.violet : KurokoPalette.amber)
                                ).opacity(0.18),
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                    .help(store.isReplayMode ? "리플레이 표시 중 — 클릭 시 실시간 방송 연결 전환" : "클릭 시 리플레이 샘플 불러오기")

                    Button(action: { store.toggleCaptureExposed() }) {
                        HStack(spacing: 3.5) {
                            Image(systemName: store.captureExposed ? "eye.fill" : "eye.slash.fill")
                                .font(.system(size: 9, weight: .bold))
                            Text(store.captureExposed ? "화면 노출" : "화면 비노출")
                                .font(.system(size: 9.5, weight: .bold))
                                .lineLimit(1)
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        .foregroundStyle(store.captureExposed ? Color.white : KurokoPalette.cyan)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(
                            store.captureExposed
                                ? KurokoPalette.coral.opacity(0.88)
                                : KurokoPalette.cyan.opacity(0.15),
                            in: Capsule()
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    store.captureExposed
                                        ? KurokoPalette.coral
                                        : KurokoPalette.cyan.opacity(0.45),
                                    lineWidth: 0.8
                                )
                        )
                    }
                    .buttonStyle(.plain)
                    .help(store.captureExposed ? "현재 송출 화면에 노출 중 — 클릭 시 비노출 전환 (⌃⌥S)" : "현재 송출 화면에서 비노출 중 — 클릭 시 노출 전환 (⌃⌥S)")

                    Spacer(minLength: 4)

                    if store.clickThrough {
                        Text("통과 ⌃⌥X")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(KurokoPalette.amber)
                    } else {
                        Button(action: { store.refreshNow() }) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(KurokoPalette.ice.opacity(0.85))
                        }
                        .buttonStyle(.plain)
                        .help("라이브 채팅 새로고침 (⌃⌥L)")

                        Button(action: { store.translucent.toggle() }) {
                            Image(systemName: store.translucent ? "circle.lefthalf.filled" : "circle.fill")
                                .font(.system(size: 10.5))
                                .foregroundStyle(KurokoPalette.ice.opacity(0.85))
                        }
                        .buttonStyle(.plain)
                        .help("투명도 전환 (⌃⌥O)")

                        Button(action: {
                            store.minimized.toggle()
                            store.onPanelSync(store)
                        }) {
                            Image(systemName: store.minimized ? "plus.rectangle.fill" : "minus")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(KurokoPalette.amber)
                                .frame(width: 20, height: 18)
                                .background(KurokoPalette.amber.opacity(0.16), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .help(store.minimized ? "창 펼치기" : "창 접기")

                        Button(action: { store.onQuit() }) {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Color(red: 0.98, green: 0.45, blue: 0.45))
                                .frame(width: 20, height: 18)
                                .background(Color.red.opacity(0.18), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .help("Kuroko 닫기")
                    }
                }
            }
            .frame(height: 24)

            if !store.minimized {
                Group {
                    if store.isReplayMode {
                        ReplayChatFeedView(messages: store.replayMessages)
                    } else {
                        LiveChatWebView(
                            videoID: store.videoID,
                            channelConfigured: !store.channelID.isEmpty,
                            reloadToken: store.reloadToken
                        )
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .background(KurokoPalette.slotBg.opacity(0.45), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                HStack(spacing: 6) {
                    Text("⌃⌥C 숨김 · ⌃⌥S 노출 · ⌃⌥X 통과 · ⌃⌥O 투명 · ⌃⌥L 새로고침")
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .foregroundStyle(KurokoPalette.muted.opacity(0.85))
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    if !store.clickThrough {
                        ZStack {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(KurokoPalette.cyan.opacity(0.85))
                            WindowResizeGrip()
                        }
                        .frame(width: 18, height: 18)
                        .help("창 크기 조절")
                    }
                }
                .frame(height: 16)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(KurokoPalette.panelBg.opacity(surfaceOpacity))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(borderGradient, lineWidth: 1.3)
        )
    }
}

final class KurokoAppDelegate: NSObject, NSApplicationDelegate {
    private var panel: StealthChatPanel!
    private var store: KurokoStore!
    private var savedExpandedHeight: CGFloat = 560
    private let minimizedHeight: CGFloat = 46
    private var isMinimizedState: Bool = false
    private var currentCaptureExposed: Bool = false

    private static func argValue(_ flag: String) -> String? {
        let args = CommandLine.arguments
        if let idx = args.firstIndex(of: flag), idx + 1 < args.count {
            return args[idx + 1]
        }
        return nil
    }

    private static func resolveReplayPath() -> String? {
        if let explicit = argValue("--replay") {
            return explicit
        }
        let fm = FileManager.default
        if let resURL = Bundle.main.resourceURL?.appendingPathComponent("sample_masked_chat.json"),
           fm.fileExists(atPath: resURL.path) {
            return resURL.path
        }
        let exeDir = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
        let candidates = [
            exeDir.appendingPathComponent("../../../assets/sample_masked_chat.json").standardizedFileURL.path,
            exeDir.appendingPathComponent("../assets/sample_masked_chat.json").standardizedFileURL.path,
            URL(fileURLWithPath: fm.currentDirectoryPath).appendingPathComponent("assets/sample_masked_chat.json").path,
        ]
        return candidates.first { fm.fileExists(atPath: $0) }
    }

    private func makeStealthPanel(frame: NSRect, exposed: Bool, clickThrough: Bool) -> StealthChatPanel {
        let p = StealthChatPanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel, .resizable],
            backing: .buffered,
            defer: false
        )
        p.isReleasedWhenClosed = false
        p.title = ""
        p.sharingType = exposed ? .readOnly : .none
        p.animationBehavior = .none
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.isFloatingPanel = true
        p.hidesOnDeactivate = false
        p.isMovableByWindowBackground = true
        p.ignoresMouseEvents = clickThrough
        p.level = .popUpMenu
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        p.isRestorable = false
        p.minSize = NSSize(width: 340, height: minimizedHeight)
        p.maxSize = NSSize(width: 720, height: 1100)

        if !exposed {
            guard p.sharingType == .none else {
                fputs("Kuroko: failed to enforce NSWindow.sharingType = .none\n", stderr)
                exit(1)
            }
        }

        let hosting = NSHostingView(rootView: KurokoHUDView(store: store))
        if #available(macOS 13.0, *) {
            hosting.sizingOptions = []
        }
        hosting.translatesAutoresizingMaskIntoConstraints = true
        hosting.autoresizingMask = [.width, .height]
        hosting.frame = NSRect(origin: .zero, size: frame.size)
        p.contentView = hosting
        p.setFrame(frame, display: true, animate: false)
        return p
    }

    private func replacePanel(exposed: Bool, clickThrough: Bool) {
        let oldPanel = self.panel
        let targetFrame = oldPanel?.frame ?? NSRect(x: 2152, y: 826, width: 390, height: savedExpandedHeight)
        let wasVisible = oldPanel?.isVisible ?? true

        // Destroy the previous CGWindowID completely so active OBS SCStream sessions
        // immediately drop any previously-exposed window surface and remote WebKit layers.
        if let old = oldPanel {
            old.isReleasedWhenClosed = false
            old.orderOut(nil)
            old.contentView = nil
            old.close()
        }

        // Create a brand-new NSPanel (fresh CGWindowID) born with the target sharingType.
        let newPanel = makeStealthPanel(frame: targetFrame, exposed: exposed, clickThrough: clickThrough)
        self.panel = newPanel
        self.currentCaptureExposed = exposed
        if wasVisible {
            newPanel.orderFrontRegardless()
        }
        writeRuntimeState(panel: newPanel, sharingNone: newPanel.sharingType == .none)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let screen = NSScreen.main ?? NSScreen.screens.first
        guard let screen else {
            fputs("Kuroko: no active screen\n", stderr)
            exit(1)
        }

        let envChannel = ProcessInfo.processInfo.environment["KUROKO_CHANNEL_ID"]
        let cliChannel = Self.argValue("--channel")
        if let cliChannel, !cliChannel.isEmpty {
            UserDefaults.standard.set(cliChannel, forKey: channelDefaultsKey)
        }
        let savedChannel = UserDefaults.standard.string(forKey: channelDefaultsKey)
        let channelID = cliChannel ?? envChannel ?? savedChannel ?? ""

        let forcedVideoID = Self.argValue("--video")
        let replayPath = Self.resolveReplayPath()
        let startInReplay = CommandLine.arguments.contains("--replay") || CommandLine.arguments.contains("--replay-demo")
        let allowCapture = CommandLine.arguments.contains("--allow-capture")

        store = KurokoStore(
            channelID: channelID,
            forcedVideoID: forcedVideoID,
            replayFilePath: replayPath,
            startInReplay: startInReplay,
            captureExposed: allowCapture
        )

        let visible = screen.visibleFrame
        let width: CGFloat = 390
        let height: CGFloat = min(savedExpandedHeight, visible.height - 80)
        savedExpandedHeight = height
        let initialFrame = NSRect(
            x: round(visible.maxX - width - 18),
            y: round(visible.maxY - height - 24),
            width: width,
            height: height
        )

        let p = makeStealthPanel(frame: initialFrame, exposed: allowCapture, clickThrough: false)
        self.panel = p
        self.currentCaptureExposed = allowCapture

        store.onQuit = {
            NSApplication.shared.terminate(nil)
        }
        store.onPanelSync = { [weak self] s in
            guard let self, let panel = self.panel else { return }
            if s.captureExposed != self.currentCaptureExposed {
                let targetExposed = s.captureExposed
                let targetClickThrough = s.clickThrough
                self.currentCaptureExposed = targetExposed
                DispatchQueue.main.async { [weak self] in
                    self?.replacePanel(exposed: targetExposed, clickThrough: targetClickThrough)
                }
                return
            }
            panel.ignoresMouseEvents = s.clickThrough
            if s.minimized != self.isMinimizedState {
                if !self.isMinimizedState && panel.frame.height >= 160 {
                    self.savedExpandedHeight = panel.frame.height
                }
                self.isMinimizedState = s.minimized
                let targetH = s.minimized ? self.minimizedHeight : self.savedExpandedHeight
                var f = panel.frame
                let top = f.maxY
                f.size.height = targetH
                f.origin.y = round(top - targetH)
                panel.setFrame(f, display: true, animate: false)
            }
            self.writeRuntimeState(panel: panel, sharingNone: panel.sharingType == .none)
        }

        p.orderFrontRegardless()

        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("ai.mangowhois.kuroko.toggleCapture"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.store.toggleCaptureExposed()
        }

        registerHotkeys()
        writeRuntimeState(panel: p, sharingNone: !allowCapture)
        store.start()
    }

    private func registerHotkeys() {
        let hotkeyMask: NSEvent.ModifierFlags = [.control, .option]
        let handleKey: (NSEvent) -> Void = { [weak self] event in
            guard let self else { return }
            let mods = event.modifierFlags.intersection([.command, .option, .control, .shift])
            guard mods == hotkeyMask else { return }
            let chars = event.charactersIgnoringModifiers?.lowercased() ?? ""
            DispatchQueue.main.async {
                if chars == "c" {
                    if self.panel.isVisible { self.panel.orderOut(nil) } else { self.panel.orderFrontRegardless() }
                } else if chars == "s" {
                    self.store.toggleCaptureExposed()
                } else if chars == "x" {
                    self.store.clickThrough.toggle()
                    self.store.onPanelSync(self.store)
                } else if chars == "o" {
                    self.store.translucent.toggle()
                } else if chars == "l" {
                    self.store.refreshNow()
                }
            }
        }
        _ = NSEvent.addGlobalMonitorForEvents(matching: .keyDown, handler: handleKey)
        _ = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handleKey(event)
            return event
        }
    }

    private func writeRuntimeState(panel: NSPanel, sharingNone: Bool) {
        let state: [String: Any] = [
            "pid": ProcessInfo.processInfo.processIdentifier,
            "windowNumber": panel.windowNumber,
            "sharingType": sharingNone ? "none" : "readOnly",
            "frame": [
                "x": Int(panel.frame.origin.x),
                "y": Int(panel.frame.origin.y),
                "w": Int(panel.frame.size.width),
                "h": Int(panel.frame.size.height)
            ]
        ]
        if let data = try? JSONSerialization.data(withJSONObject: state, options: [.prettyPrinted]) {
            try? data.write(to: URL(fileURLWithPath: stateFilePath))
        }
    }
}

@main
struct KurokoApp {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = KurokoAppDelegate()
        app.delegate = delegate
        app.run()
    }
}
