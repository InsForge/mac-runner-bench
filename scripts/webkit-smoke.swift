// webkit-smoke: does WebKit work in this VM? Creates a WKWebView in an offscreen window, loads a
// data: URL with a WebGL canvas, and checks that the navigation finishes, JavaScript runs, a
// snapshot renders, and WebKit's GPU process is up. Customers' `swift test` suites that use
// WebKit need all four. Exits 0 on PASS, 1 on FAIL; prints one "WEBKIT ..." line per check.
import AppKit
import WebKit

let navTimeout: TimeInterval = 30
let stepTimeout: TimeInterval = 15

final class Nav: NSObject, WKNavigationDelegate {
    var finished = false
    var error: String?
    func webView(_ w: WKWebView, didFinish n: WKNavigation!) { finished = true }
    func webView(_ w: WKWebView, didFail n: WKNavigation!, withError e: Error) { error = "\(e)" }
    func webView(_ w: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) { error = "\(e)" }
    func webViewWebContentProcessDidTerminate(_ w: WKWebView) { error = "web content process terminated" }
}

// Spins the main run loop until done() or the timeout; true when done() came first.
func spin(_ timeout: TimeInterval, until done: () -> Bool) -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    while !done() && Date() < deadline {
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    }
    return done()
}

func ms(since t0: Date) -> Int { Int(Date().timeIntervalSince(t0) * 1000) }

func gpuProcess() -> String? {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
    p.arguments = ["-lf", "com.apple.WebKit.GPU"]
    let out = Pipe()
    p.standardOutput = out
    guard (try? p.run()) != nil else { return nil }
    p.waitUntilExit()
    let s = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    let line = s.split(separator: "\n").first.map(String.init)
    return p.terminationStatus == 0 ? line : nil
}

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)

let frame = NSRect(x: -10000, y: -10000, width: 320, height: 240)
let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
let web = WKWebView(frame: NSRect(origin: .zero, size: frame.size), configuration: WKWebViewConfiguration())
window.contentView = web
window.orderFrontRegardless()

let nav = Nav()
web.navigationDelegate = nav
let html = """
<html><body style="background:#3a7"><canvas id="c" width="64" height="64"></canvas><script>
const gl = document.getElementById("c").getContext("webgl");
if (gl) { gl.clearColor(0.2, 0.4, 0.8, 1); gl.clear(gl.COLOR_BUFFER_BIT); }
document.title = "ok " + (gl ? "webgl=" + gl.getParameter(gl.VERSION) : "webgl=none");
</script></body></html>
"""
let url = URL(string: "data:text/html;base64," + Data(html.utf8).base64EncodedString())!

var failed = false
func check(_ name: String, _ ok: Bool, _ detail: String) {
    print("WEBKIT \(name): \(ok ? "PASS" : "FAIL") (\(detail))")
    if !ok { failed = true }
}

var t0 = Date()
web.load(URLRequest(url: url))
_ = spin(navTimeout) { nav.finished || nav.error != nil }
check("navigation", nav.finished, nav.finished ? "\(ms(since: t0)) ms"
      : (nav.error ?? "no didFinish within \(Int(navTimeout)) s"))

if nav.finished {
    t0 = Date()
    var title: String?
    var jsErr: String?
    web.evaluateJavaScript("document.title") { r, e in
        title = (r as? String) ?? "?"
        jsErr = e.map { "\($0)" }
    }
    let jsDone = spin(stepTimeout) { title != nil }
    check("javascript", jsDone && jsErr == nil && (title ?? "").hasPrefix("ok"),
          jsDone ? "\(ms(since: t0)) ms, title=\(title ?? "") \(jsErr ?? "")" : "no result within \(Int(stepTimeout)) s")

    t0 = Date()
    var shot: NSImage?
    var shotErr: String?
    var shotDone = false
    web.takeSnapshot(with: nil) { img, e in
        shot = img
        shotErr = e.map { "\($0)" }
        shotDone = true
    }
    let rendered = spin(stepTimeout) { shotDone }
    check("snapshot", rendered && shot != nil, rendered
          ? "\(ms(since: t0)) ms, \(shot.map { "\(Int($0.size.width))x\(Int($0.size.height))" } ?? "none") \(shotErr ?? "")"
          : "no snapshot within \(Int(stepTimeout)) s")
}

let gpu = gpuProcess()
check("gpu process", gpu != nil, gpu ?? "no com.apple.WebKit.GPU process")
print("WEBKIT: \(failed ? "FAIL" : "PASS")")
exit(failed ? 1 : 0)
