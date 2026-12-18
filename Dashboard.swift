import SwiftUI
import Cocoa

@MainActor
struct Dashboard: View {
    @ObservedObject var app: App
    @State private var captureAllowed = CGPreflightScreenCaptureAccess()
    @State private var typingAllowed = AXIsProcessTrusted()
    private var empty: Bool { app.response.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty }
    private let ink = Color(red:0.34,green:0.33,blue:0.89)

    var body: some View {
        if app.connecting { Connection(app:app) }
        else { workspace }
    }

    private var workspace: some View {
        VStack(alignment:.leading,spacing:18) {
            HStack(spacing:12) {
                Image(systemName:"cursorarrow.rays").font(.system(size:23,weight:.medium))
                    .foregroundStyle(.white).frame(width:44,height:44)
                    .background(ink.gradient,in:RoundedRectangle(cornerRadius:12))
                VStack(alignment:.leading,spacing:2) {
                    Text("Pointwise").font(.system(size:23,weight:.bold))
                    Button { app.connecting = true } label: {
                        Label((app.provider?.rawValue ?? "") + " · Account",systemImage:"person.crop.circle")
                    }.buttonStyle(.link).disabled(app.busy)
                }
                Spacer()
                Button { app.runQuery() } label: {
                    Label("Capture screen   F5",systemImage:"viewfinder").padding(.horizontal,6)
                }.buttonStyle(.borderedProminent).tint(ink).controlSize(.large).disabled(app.busy)
            }
            VStack(alignment:.leading,spacing:0) {
                HStack {
                    Text("Answer").font(.headline)
                    Text("\(app.response.count) characters").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(app.response,forType:.string)
                        app.status = "Copied to clipboard"
                    } label: { Label("Copy",systemImage:"doc.on.doc") }
                    Button { app.response = ""; app.status = "Ready" } label: {
                        Label("Clear",systemImage:"trash")
                    }
                }.disabled(empty || app.busy).padding(12)
                Divider()
                ZStack(alignment:.topLeading) {
                    TextEditor(text:$app.response).font(.system(size:16)).lineSpacing(4)
                        .scrollContentBackground(.hidden).padding(12).disabled(app.busy)
                        .accessibilityLabel("Answer")
                    if app.response.isEmpty {
                        Text("Capture a question or write your own response here.")
                            .font(.system(size:16)).foregroundStyle(.tertiary)
                            .padding(.horizontal,17).padding(.vertical,12).allowsHitTesting(false)
                    }
                }.frame(minHeight:145)
                Divider()
                HStack(spacing:10) {
                    if app.busy {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName:"info.circle").foregroundStyle(.secondary)
                    }
                    Text(app.status).font(.callout).lineLimit(3).help(app.status)
                    Spacer()
                    if app.busy {
                        Button("Stop   F5") { app.stop() }.controlSize(.large)
                    } else {
                        Button { app.typeAnswer() } label: {
                            Label("Type answer   ⇧F5",systemImage:"keyboard")
                        }.controlSize(.large).disabled(empty)
                    }
                }.padding(12)
            }.background(Color(nsColor:.textBackgroundColor),in:RoundedRectangle(cornerRadius:12))
                .overlay(RoundedRectangle(cornerRadius:12).stroke(.quaternary))
            VStack(alignment:.leading,spacing:8) {
                Label("Capture hides this window and sends the full display under your pointer to OpenAI after 3 seconds.",systemImage:"display")
                Label("Type gives you 5 seconds to focus a field. Breaks last 5–45 seconds. Press F5 to stop.",systemImage:"timer")
            }.foregroundStyle(.secondary).font(.callout).fixedSize(horizontal:false,vertical:true)
            Divider()
            HStack {
                Text("Permissions").font(.headline)
                Spacer()
                permission("Screen Recording",captureAllowed) {
                    if !captureAllowed { _ = CGRequestScreenCaptureAccess() }
                    app.privacy()
                }
                permission("Accessibility",typingAllowed) { app.accessibilitySettings() }
            }
        }.padding(.horizontal,24).padding(.bottom,22).padding(.top,8)
            .frame(minWidth:560,minHeight:490)
            .onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)) { _ in
                captureAllowed = CGPreflightScreenCaptureAccess()
                typingAllowed = AXIsProcessTrusted()
            }
    }
    func permission(_ name:String,_ allowed:Bool,action:@escaping ()->Void) -> some View {
        Button(action:action) {
            Label(name,systemImage:allowed ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .foregroundStyle(allowed ? Color.green : Color.orange,Color.primary)
        }.help(allowed ? "Allowed" : "Open settings to allow access")
    }
}

extension App {
    func prepareWindow() {
        let root = NSMenu()
        let main = root.addItem(withTitle:"Pointwise",action:nil,keyEquivalent:"")
        main.submenu = NSMenu(title:"Pointwise")
        main.submenu?.addItem(withTitle:"Hide Pointwise",action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        main.submenu?.addItem(withTitle:"Quit Pointwise",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let edit = root.addItem(withTitle:"Edit",action:nil,keyEquivalent:"")
        edit.submenu = NSMenu(title:"Edit")
        for (name,action,key) in [("Undo","undo:","z"),("Cut","cut:","x"),("Copy","copy:","c"),("Paste","paste:","v"),("Select All","selectAll:","a")] {
            edit.submenu?.addItem(withTitle:name,action:NSSelectorFromString(action),keyEquivalent:key)
        }
        let view = root.addItem(withTitle:"Window",action:nil,keyEquivalent:"")
        view.submenu = NSMenu(title:"Window")
        view.submenu?.addItem(withTitle:"Close",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        NSApp.mainMenu = root
        let w = NSWindow(contentViewController:NSHostingController(rootView:Dashboard(app:self)))
        w.styleMask = [.titled,.closable,.miniaturizable,.resizable]
        w.title = "Pointwise"
        w.titleVisibility = .hidden
        w.titlebarAppearsTransparent = true
        w.isReleasedWhenClosed = false
        w.setContentSize(NSSize(width:620,height:540))
        w.center()
        w.setFrameAutosaveName("Pointwise")
        window = w
        openWindow()
    }
    @objc func openWindow() {
        NSApp.activate(ignoringOtherApps:true)
        window?.makeKeyAndOrderFront(nil)
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows:Bool)->Bool {
        openWindow()
        return true
    }
    @objc func accessibilitySettings() {
        NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
    func stop() {
        job?.cancel()
        show("Canceled")
    }
    func countdown(_ seconds:Int, message:String) async throws {
        for n in (1...seconds).reversed() {
            try Task.checkCancellation()
            item.button?.title = " \(n)s"
            status = "\(message) · \(n)s"
            try await Task.sleep(nanoseconds:1_000_000_000)
        }
    }
}
