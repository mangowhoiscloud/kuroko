import AppKit
import ScreenCaptureKit

// Silent, broadcast-safe stealth verifier for Kuroko.
// Verifies via CGWindowList and macOS ScreenCaptureKit (same API as OBS Display Capture)
// that the active Kuroko HUD window enforces NSWindow.SharingType.none and leaks 0 border pixels.

@main
struct VerifyStealth {
    struct Report: Encodable {
        let pid: Int32
        let windowNumber: Int
        let cgWindowFoundOnScreen: Bool
        let cgSharingState: Int
        let sckScreenshotSucceeded: Bool
        let sckHudBorderPixels: Int
        let stealthVerified: Bool
    }

    @MainActor
    static func run() async throws {
        let stateURL = URL(fileURLWithPath: "/tmp/kuroko_hud_state.json")
        let data = try Data(contentsOf: stateURL)
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let pid = obj["pid"] as? Int32,
              let winNum = obj["windowNumber"] as? Int,
              let frame = obj["frame"] as? [String: Int] else {
            fputs("VerifyStealth: invalid state json at /tmp/kuroko_hud_state.json\n", stderr)
            exit(2)
        }

        let cgList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        let cgWin = cgList.first {
            ($0[kCGWindowOwnerPID as String] as? Int32) == pid &&
            ($0[kCGWindowNumber as String] as? Int) == winNum
        }
        let cgFound = cgWin != nil
        let cgSharingState = (cgWin?[kCGWindowSharingState as String] as? Int) ?? -1

        var sckShotOk = false
        var hudBorderPixels = -1

        if CGPreflightScreenCaptureAccess() {
            let shareable = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            if let screen = NSScreen.main,
               let screenNum = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
               let scDisplay = shareable.displays.first(where: { $0.displayID == screenNum.uint32Value }) {
                let fx = CGFloat(frame["x"] ?? 0)
                let fy = CGFloat(frame["y"] ?? 0)
                let fw = CGFloat(frame["w"] ?? 390)
                let fh = CGFloat(frame["h"] ?? 560)
                let sourceRect = CGRect(
                    x: fx - screen.frame.minX,
                    y: screen.frame.maxY - (fy + fh),
                    width: fw,
                    height: fh
                )
                let filter = SCContentFilter(display: scDisplay, excludingWindows: [])
                let config = SCStreamConfiguration()
                config.sourceRect = sourceRect
                config.width = Int(fw)
                config.height = Int(fh)
                config.showsCursor = false

                let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
                sckShotOk = true
                let w = image.width, h = image.height
                var buf = [UInt8](repeating: 0, count: w * h * 4)
                buf.withUnsafeMutableBytes { ptr in
                    if let ctx = CGContext(
                        data: ptr.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
                    ) {
                        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
                    }
                }
                var cyanCount = 0
                for x in 20..<(w - 20) {
                    let idx = 4 * (w * 1 + x)
                    let r = Int(buf[idx]), g = Int(buf[idx + 1]), b = Int(buf[idx + 2])
                    if abs(r - 56) < 25 && abs(g - 189) < 25 && abs(b - 248) < 25 {
                        cyanCount += 1
                    }
                }
                hudBorderPixels = cyanCount
            }
        }

        let verified = cgFound && cgSharingState == 0 && sckShotOk && hudBorderPixels == 0
        let report = Report(
            pid: pid,
            windowNumber: winNum,
            cgWindowFoundOnScreen: cgFound,
            cgSharingState: cgSharingState,
            sckScreenshotSucceeded: sckShotOk,
            sckHudBorderPixels: hudBorderPixels,
            stealthVerified: verified
        )
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        FileHandle.standardOutput.write(try enc.encode(report))
        print("")
        exit(verified ? 0 : 1)
    }

    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        Task { @MainActor in
            do {
                try await run()
            } catch {
                fputs("VerifyStealth error: \(error)\n", stderr)
                exit(1)
            }
        }
        app.run()
    }
}
