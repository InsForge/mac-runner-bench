// The app each build opens at the end: one colour and one big number, the build's own, passed at launch.
import SwiftUI

@main struct PhoneApp: App { var body: some Scene { WindowGroup { PhoneView() } } }

struct PhoneView: View {
    let n = Int(CommandLine.arguments.dropFirst().first ?? "") ?? 0
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hue: Double(n) * 0.13, saturation: 0.75, brightness: 1), Color(hue: Double(n) * 0.13 + 0.12, saturation: 0.9, brightness: 0.75)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            Text("\(n)").font(.system(size: 260, weight: .black, design: .rounded)).foregroundStyle(.white)
        }
    }
}
