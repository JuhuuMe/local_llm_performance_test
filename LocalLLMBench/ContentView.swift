import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            ChatView()
                .tabItem { Label("Chat", systemImage: "bubble.left.and.bubble.right") }
            TestView()
                .tabItem { Label("Test", systemImage: "speedometer") }
        }
    }
}
