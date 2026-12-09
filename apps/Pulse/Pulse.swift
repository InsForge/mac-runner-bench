// One SwiftUI file, built for every Apple platform the CI image has.
// Shows the commit it was built from and a live, animated counter.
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

    #if os(watchOS)
    let big: CGFloat = 30, small: CGFloat = 11, ring: CGFloat = 120
    #elseif os(tvOS)
    let big: CGFloat = 120, small: CGFloat = 38, ring: CGFloat = 640
    #else
    let big: CGFloat = 64, small: CGFloat = 20, ring: CGFloat = 330
    #endif

    var platform: String {
        #if os(watchOS)
        return "watchOS"
        #elseif os(tvOS)
        return "tvOS"
        #elseif os(visionOS)
        return "visionOS"
        #else
        return "iOS"
        #endif
    }

    var body: some View {
        TimelineView(.animation) { ctx in
            let t = ctx.date.timeIntervalSince(start)
            ZStack {
                LinearGradient(colors: [hue(t * 0.08), hue(t * 0.08 + 0.35)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                    .ignoresSafeArea()
                ForEach(0..<3) { i in
                    Circle()
                        .trim(from: 0, to: 0.72)
                        .stroke(Color.white.opacity(0.85 - Double(i) * 0.25),
                                style: StrokeStyle(lineWidth: ring / 22, lineCap: .round))
                        .frame(width: ring - CGFloat(i) * ring / 5, height: ring - CGFloat(i) * ring / 5)
                        .rotationEffect(.degrees(t * (120 + Double(i) * 70) * (i % 2 == 0 ? 1 : -1)))
                }
                VStack(spacing: big / 6) {
                    Text(platform)
                        .font(.system(size: small, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.9))
                    Text(String(format: "%.1f", t))
                        .font(.system(size: big, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                    Text(sha)
                        .font(.system(size: small, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.9))
                }
            }
        }
    }

    func hue(_ x: Double) -> Color {
        Color(hue: x.truncatingRemainder(dividingBy: 1), saturation: 0.75, brightness: 0.85)
    }
}
