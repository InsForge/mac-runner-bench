// One SwiftUI file, built for every Apple platform the CI image has.
// Shows the commit it was built from and the seconds of the wall clock, so every device shows the same beat.
import SwiftUI

@main
struct PulseApp: App {
    var body: some Scene {
        WindowGroup { PulseView() }
    }
}

struct PulseView: View {
    let sha = (Bundle.main.object(forInfoDictionaryKey: "PulseCommit") as? String) ?? "local"
    let start = Date()

    var platform: String {
        #if os(watchOS)
        return "Apple Watch"
        #elseif os(tvOS)
        return "Apple TV"
        #elseif os(visionOS)
        return "Vision Pro"
        #else
        return UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
        #endif
    }

    var body: some View {
        GeometryReader { geo in
        let ring = min(geo.size.width, geo.size.height) * 0.78
        let big = ring / 4.2, small = ring / 15
        TimelineView(.animation) { ctx in
            let t = ctx.date.timeIntervalSince(start)
            let w = ctx.date.timeIntervalSinceReferenceDate
            ZStack {
                LinearGradient(colors: [hue(w * 0.12), hue(w * 0.12 + 0.35)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                    .ignoresSafeArea()
                ForEach(0..<3) { i in
                    Circle()
                        .trim(from: 0, to: 0.72)
                        .stroke(Color.white.opacity(0.85 - Double(i) * 0.25),
                                style: StrokeStyle(lineWidth: ring / 22, lineCap: .round))
                        .frame(width: ring - CGFloat(i) * ring / 5, height: ring - CGFloat(i) * ring / 5)
                        .rotationEffect(.degrees(w * (120 + Double(i) * 70) * (i % 2 == 0 ? 1 : -1)))
                }
                VStack(spacing: big / 6) {
                    Text(platform)
                        .font(.system(size: small, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.9))
                    Text(String(format: "%04.1f", w.truncatingRemainder(dividingBy: 60)))
                        .font(.system(size: big, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                    Text(sha)
                        .font(.system(size: small, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.9))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        }
        .ignoresSafeArea()
    }

    func hue(_ x: Double) -> Color {
        Color(hue: x.truncatingRemainder(dividingBy: 1), saturation: 0.75, brightness: 0.85)
    }
}
