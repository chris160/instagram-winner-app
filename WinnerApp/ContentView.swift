import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "Nothing here yet",
                systemImage: "trophy",
                description: Text("The first screen goes here.")
            )
            .navigationTitle("Winner")
        }
    }
}

#Preview {
    ContentView()
}
