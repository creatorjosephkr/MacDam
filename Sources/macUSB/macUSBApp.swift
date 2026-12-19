import SwiftUI
import AppKit

@main
struct macUSBApp: App {
    @State private var viewModel = AppViewModel()

    init() {
        // Prevent duplicate app instances: activate the already-running instance and exit.
        if let bundleID = Bundle.main.bundleIdentifier {
            let currentPID = NSRunningApplication.current.processIdentifier
            let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
                .filter { $0.processIdentifier != currentPID && !$0.isTerminated }
            if let existing = others.first {
                existing.activate(options: [.activateAllWindows, .activateIgnoringOtherApps])
                exit(0)
            }
        }
        NSApplication.shared.setActivationPolicy(.regular)
    }

    var body: some Scene {
        WindowGroup("MacDAM") {
            ContentView(viewModel: viewModel)
                .frame(minWidth: 940, idealWidth: 1000, minHeight: 760, idealHeight: 820)
                .font(.system(size: 15))
        }
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(after: .appInfo) {
                Divider()

                Button("개발자 블로그") {
                    if let url = URL(string: "https://blog.naver.com/josephk1010") {
                        NSWorkspace.shared.open(url)
                    }
                }

                Button("GitHub 저장소") {
                    if let url = URL(string: "https://github.com/creatorjosephkr/MacDam") {
                        NSWorkspace.shared.open(url)
                    }
                }

                Button("개발자 후원") {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        viewModel.showSponsorModal = true
                    }
                }

                Divider()

                Button("개인정보처리방침") {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        viewModel.showPrivacyModal = true
                    }
                }
            }

            // Remove all unnecessary default macOS menus
            CommandGroup(replacing: .newItem) {}
            CommandGroup(replacing: .saveItem) {}
            CommandGroup(replacing: .undoRedo) {}
            CommandGroup(replacing: .pasteboard) {}
            CommandGroup(replacing: .textEditing) {}
            CommandGroup(replacing: .textFormatting) {}
            CommandGroup(replacing: .toolbar) {}
            CommandGroup(replacing: .sidebar) {}
            CommandGroup(replacing: .windowSize) {}
            CommandGroup(replacing: .windowArrangement) {}
            CommandGroup(replacing: .help) {}
        }
    }
}
