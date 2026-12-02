import SwiftUI

struct ContentView: View {
    @State private var counter = Counter()
    var body: some View {
        VStack(spacing: 12) {
            Text("Count: \(counter.value)")
            Button("Increment") { counter.increment() }
        }
        .padding()
    }
}
