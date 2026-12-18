import SwiftUI
import Security

enum Provider: String {
    case chat = "ChatGPT via Codex"
    case api = "OpenAI API"
    static var saved: Provider? {
        Provider(rawValue: UserDefaults.standard.string(forKey:"provider") ?? "")
    }
}

enum Vault {
    static var query: JSON {
        [kSecClass as String:kSecClassGenericPassword,
         kSecAttrService as String:Bundle.main.bundleIdentifier ?? "local.pointwise",
         kSecAttrAccount as String:"OpenAI Responses"]
    }
    static func save(_ key:String) throws {
        guard key.hasPrefix("sk-"), key.count > 20,
              key.utf8.allSatisfy({ $0 > 32 && $0 < 127 }) else {
            throw Issue("Enter a complete OpenAI secret key starting with sk-.")
        }
        let data: JSON = [kSecValueData as String:Data(key.utf8)]
        var result = SecItemUpdate(query as CFDictionary,data as CFDictionary)
        if result == errSecItemNotFound {
            result = SecItemAdd(query.merging(data){_,v in v} as CFDictionary,nil)
        }
        guard result == errSecSuccess else { throw Issue("Could not save the key. Check Keychain access.") }
    }
    static func read() throws -> String {
        var q = query
        q[kSecReturnData as String] = true
        var item:CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary,&item) == errSecSuccess,
              let bytes = item as? Data, let key = String(data:bytes,encoding:.utf8) else {
            throw Issue("Open Account to enter your API key again.")
        }
        return key
    }
    static func remove() throws {
        let result = SecItemDelete(query as CFDictionary)
        guard result == errSecSuccess || result == errSecItemNotFound else {
            throw Issue("Keychain could not remove the key. Please try again.")
        }
    }
}

func parseResponse(_ data:Data) throws -> Answer {
    let body = try JSONSerialization.jsonObject(with:data) as? JSON
    guard body?["status"] as? String == "completed",let output = body?["output"] as? [JSON] else {
        throw Issue("Incomplete API response. Please retry.")
    }
    for message in output where message["type"] as? String == "message" {
        for part in message["content"] as? [JSON] ?? [] where part["type"] as? String == "output_text" {
            if let text = part["text"] as? String { return try parse(Data(text.utf8)) }
        }
    }
    throw Issue("The model returned no answer.")
}

func apiAnswer(_ image:Data, prompt:String, schema:JSON) async throws -> Answer {
    let content:[JSON] = [["type":"input_text","text":prompt],
                          ["type":"input_image","detail":"original","image_url":"data:image/jpeg;base64,"+image.base64EncodedString()]]
    let format:JSON = ["type":"json_schema","name":"answer","schema":schema,"strict":true]
    let body:JSON = ["model":"gpt-5.4","store":false,"input":[["role":"user","content":content]],"text":["format":format]]
    var request = URLRequest(url:URL(string:"https://api.openai.com/v1/responses")!)
    request.httpMethod = "POST"
    request.timeoutInterval = 90
    request.setValue("application/json",forHTTPHeaderField:"Content-Type")
    request.setValue("Bearer " + (try Vault.read()),forHTTPHeaderField:"Authorization")
    request.httpBody = try JSONSerialization.data(withJSONObject:body)
    let session = URLSession(configuration:.ephemeral)
    defer { session.invalidateAndCancel() }
    let (data,reply) = try await session.data(for:request)
    switch (reply as? HTTPURLResponse)?.statusCode {
    case 200: return try parseResponse(data)
    case 401: throw Issue("API key rejected. Replace it in Account.")
    case 429: throw Issue("Check your OpenAI API billing or rate limits.")
    default: throw Issue("Request failed. Check GPT-5.4 access and try again.")
    }
}

func chatLogin(_ status:String) -> Bool {
    status.localizedCaseInsensitiveContains("logged in using ChatGPT") ||
    status.localizedCaseInsensitiveContains("logged in with ChatGPT")
}

@MainActor
struct Connection: View {
    @ObservedObject var app:App
    @State private var method = Provider.saved ?? .chat
    @State private var key = ""
    @State private var notice = ""
    @State private var login:Task<Void,Never>?
    @State private var needsLogin = false
    let ink = Color(red:0.34,green:0.33,blue:0.89)

    func finish(_ provider:Provider?) throws {
        if app.provider == .api && provider != .api { try Vault.remove() }
        UserDefaults.standard.set(provider?.rawValue,forKey:"provider")
        app.provider = provider
        app.connecting = provider == nil
        app.status = "Ready"
        key = ""
        if provider == nil { app.response = ""; notice = "Disconnected from Pointwise." }
    }

    func connect() {
        notice = ""
        if method == .api {
            do {
                try Vault.save(key.trimmingCharacters(in:.whitespacesAndNewlines))
                try finish(.api)
                app.status = "Key saved. First capture will verify access."
            } catch { notice = error.localizedDescription }
            return
        }
        login = Task {
            defer { login = nil }
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            do {
                try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
                defer { try? FileManager.default.removeItem(at:dir) }
                if needsLogin { _ = try await codex(["login"],in:dir,timeout:240) }
                let status = try await codex(["login","status"],in:dir,timeout:15)
                try Task.checkCancellation()
                guard chatLogin(status) else {
                    notice = "Codex uses another login. Switch to ChatGPT in Codex or choose API key."
                    return
                }
                try finish(.chat)
            } catch {
                if !Task.isCancelled {
                    needsLogin = error.localizedDescription.hasPrefix("Sign in to Codex")
                    notice = needsLogin ? "Continue in your browser to sign in with ChatGPT." : error.localizedDescription
                }
            }
        }
    }

    var body: some View {
        VStack(spacing:14) {
            Image(systemName:"cursorarrow.rays").font(.system(size:30,weight:.medium)).foregroundStyle(.white)
                .frame(width:58,height:58).background(ink.gradient,in:RoundedRectangle(cornerRadius:16))
            Text(app.provider == nil ? "Welcome to Pointwise" : "Account").font(.system(size:25,weight:.bold))
            Text(app.provider.map{"Using " + $0.rawValue} ?? "Choose how Pointwise connects to OpenAI.").foregroundStyle(.secondary)
            Picker("Connection",selection:$method) {
                Text("ChatGPT").tag(Provider.chat)
                Text("API key").tag(Provider.api)
            }.labelsHidden().pickerStyle(.segmented).disabled(login != nil)
                .onChange(of:method) { _,_ in key = ""; notice = "" }
            VStack(alignment:.leading,spacing:12) {
                if method == .chat {
                    Label("Sign in with ChatGPT",systemImage:"person.crop.circle").font(.headline)
                    Text("Use your existing Codex login on this Mac. Your plan’s Codex limits apply.")
                    Link("Get Codex for Mac ↗",destination:URL(string:"https://developers.openai.com/codex/cli/")!)
                } else {
                    SecureField("OpenAI API key (sk-…)",text:$key).textFieldStyle(.roundedBorder).controlSize(.large)
                    Text("Saved in macOS Keychain. API usage is billed separately. Your first capture checks the key.")
                    Link("Create an API key ↗",destination:URL(string:"https://platform.openai.com/api-keys")!)
                }
                if app.provider == .api && method == .chat {
                    Text("Switching removes your saved Pointwise key.").foregroundStyle(.orange)
                }
                if !notice.isEmpty { Text(notice).foregroundStyle(.orange) }
                if login != nil {
                    HStack { ProgressView().controlSize(.small); Text(needsLogin ? "Complete sign-in in your browser…" : "Checking Codex…"); Spacer(); Button("Cancel"){login?.cancel()} }
                } else {
                    Button(action:connect) {
                        Text(method == .api ? "Save key and continue" : needsLogin ? "Open browser sign-in" : "Continue with ChatGPT").frame(maxWidth:.infinity)
                    }.buttonStyle(.borderedProminent).controlSize(.large).tint(ink).disabled(method == .api && key.isEmpty)
                }
            }.padding(18).background(.background,in:RoundedRectangle(cornerRadius:12))
            Text("Capture sends a full display to OpenAI. Hide private information first. Never paste a key into a chat.")
                .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
            if let active = app.provider {
                HStack {
                    Button("Back") { app.connecting = false }
                    Spacer()
                    Button(active == .api ? "Disconnect and remove key" : "Disconnect Pointwise") {
                        do { try finish(nil) } catch { notice = error.localizedDescription }
                    }
                }.disabled(login != nil)
            }
        }.fixedSize(horizontal:false,vertical:true).frame(width:410).padding(24)
            .frame(minWidth:560,maxWidth:.infinity,minHeight:500,maxHeight:.infinity)
            .onDisappear { login?.cancel(); key = "" }
    }
}
