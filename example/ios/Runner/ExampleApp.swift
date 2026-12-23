import Flutter
import SwiftUI

@main
struct ExampleApp: App {
  @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

  var body: some Scene {
    WindowGroup {
      FlutterScreen(engine: appDelegate.engine)
        .ignoresSafeArea()
    }
  }
}

/// Shows the Flutter app inside SwiftUI.
struct FlutterScreen: UIViewControllerRepresentable {
  let engine: FlutterEngine

  func makeUIViewController(context: Context) -> FlutterViewController {
    FlutterViewController(engine: engine, nibName: nil, bundle: nil)
  }

  func updateUIViewController(_ controller: FlutterViewController, context: Context) {}
}
