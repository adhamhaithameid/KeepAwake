import SwiftUI

@main
struct InstallerApp: App {
    var body: some Scene {
        WindowGroup {
            InstallerView()
        }
        .windowResizability(.contentSize)
    }
}

struct InstallerView: View {
    private enum Step: Equatable {
        case ready, working, failed(String)
    }

    @State private var step = Step.ready

    var body: some View {
        VStack(spacing: 16) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
                .accessibilityHidden(true)
            Text("Install KeepAwake")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            Text("Downloads the latest version and puts it in your Applications folder.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if case .failed(let message) = step {
                Text(message)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }

            if step == .working {
                ProgressView("Installing…")
            } else {
                Button(step == .ready ? "Install" : "Try Again") {
                    Task { await install() }
                }
                .keyboardShortcut(.defaultAction)
                .controlSize(.large)
            }
        }
        .padding(32)
        .frame(width: 380)
    }

    private func install() async {
        step = .working
        do {
            let key = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String ?? ""
            try await InstallerCore.quitRunningApp()
            let app = try await InstallerCore.install(from: InstallerCore.releases, publicKey: key, into: InstallerCore.destination)
            _ = try await NSWorkspace.shared.openApplication(at: app, configuration: .init())
            NSApp.terminate(nil)
        } catch {
            step = .failed(error.localizedDescription)
        }
    }
}
