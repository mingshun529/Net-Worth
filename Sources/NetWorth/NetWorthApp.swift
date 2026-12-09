import SwiftUI

// The starting point of the app. `@main` tells macOS to run this first.
@main
struct NetWorthApp: App {
    var body: some Scene {
        // One window titled "Net Worth" that shows ContentView.
        WindowGroup("Net Worth") {
            ContentView()
                .frame(minWidth: 700, minHeight: 450)
        }
        .defaultSize(width: 1000, height: 650)
    }
}

// What appears inside the window. For now it's a welcome screen;
// later steps replace it with the real app.
struct ContentView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "chart.pie.fill")
                .font(.system(size: 56))
                .foregroundStyle(.tint)
            Text("Net Worth Tracker")
                .font(.largeTitle.bold())
            Text("Step 1 done: the app runs. Next we'll add your holdings.")
                .foregroundStyle(.secondary)
        }
        .padding(40)
    }
}
