import AudioToolbox
import SwiftUI

struct ContentView: View {
    @State private var counter = Counter()
    @State private var sound = "Sound: idle"
    var body: some View {
        VStack(spacing: 12) {
            Text("Count: \(counter.value)")
            Button("Increment") { counter.increment() }
            Text(sound)
            Button("Play sound") {
                sound = "Sound: playing"
                // 1057: a short system tick. The completion runs once playback ends.
                AudioServicesPlaySystemSoundWithCompletion(1057) {
                    DispatchQueue.main.async { sound = "Sound: played" }
                }
            }
        }
        .padding()
    }
}
