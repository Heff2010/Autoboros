import SwiftUI
import Engine

@main
struct AutoborosApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct ContentView: View {
    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Autoboros")
                .font(.largeTitle)
            Text("Engine \(EngineInfo.version)")
                .foregroundColor(.secondary)
            TextField("Try the keyboard here", text: $text)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("tryField")
            Spacer()
        }
        .padding()
    }
}
