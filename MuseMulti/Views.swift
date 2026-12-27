import SwiftUI
import WebKit

struct RootView: View {
    @EnvironmentObject var store: AccountStore
    @State private var openAccount: Account?
    @State private var pendingDelete: Account?
    @State private var renaming: Account?
    @State private var renameText = ""
    @State private var showLimit = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        if let account = store.addAccount() {
                            openAccount = account
                        } else {
                            showLimit = true
                        }
                    } label: {
                        Label("新开账号窗口", systemImage: "plus.circle.fill")
                            .font(.headline)
                    }
                } footer: {
                    Text("每个窗口单独登录一个 Muse 账号，cookie 与缓存完全隔离，互不干扰。最多同时 \(AccountStore.maxAccounts) 个。")
                }

                if store.accounts.isEmpty {
                    Section {
                        Text("还没有账号窗口，点上面「新开账号窗口」。")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Section("账号窗口（\(store.accounts.count)/\(AccountStore.maxAccounts)）") {
                        ForEach(store.accounts) { account in
                            Button {
                                openAccount = account
                            } label: {
                                HStack(spacing: 12) {
                                    Text("\(account.seq)")
                                        .font(.headline)
                                        .foregroundStyle(.white)
                                        .frame(width: 40, height: 40)
                                        .background(Color(red: 124/255, green: 77/255, blue: 1))
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(account.name).foregroundStyle(.primary)
                                        Text("数据独立隔离").font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").foregroundStyle(.secondary)
                                }
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    pendingDelete = account
                                } label: { Label("删除", systemImage: "trash") }
                                Button {
                                    renaming = account
                                    renameText = account.name
                                } label: { Label("改名", systemImage: "pencil") }
                            }
                            .contextMenu {
                                Button {
                                    renaming = account
                                    renameText = account.name
                                } label: { Label("改名", systemImage: "pencil") }
                                Button(role: .destructive) {
                                    pendingDelete = account
                                } label: { Label("删除", systemImage: "trash") }
                            }
                        }
                    }
                }
            }
            .navigationTitle("大明 Muse 多开")
            .navigationDestination(item: $openAccount) { account in
                AccountView(account: account)
            }
            .alert("最多同时开 \(AccountStore.maxAccounts) 个账号", isPresented: $showLimit) {
                Button("好", role: .cancel) {}
            } message: {
                Text("先删一个再开新的。")
            }
            .alert("删除这个账号窗口？", isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            )) {
                Button("删除", role: .destructive) {
                    if let account = pendingDelete {
                        SessionCache.shared.discard(account)
                        WebSession.clearData(for: account)
                        store.remove(account)
                    }
                    pendingDelete = nil
                }
                Button("取消", role: .cancel) { pendingDelete = nil }
            } message: {
                Text("会清掉这个窗口的登录状态、cookie 和缓存，其他账号不受影响。")
            }
            .alert("改名", isPresented: Binding(
                get: { renaming != nil },
                set: { if !$0 { renaming = nil } }
            )) {
                TextField("名字", text: $renameText)
                Button("保存") {
                    if let account = renaming { store.rename(account, to: renameText) }
                    renaming = nil
                }
                Button("取消", role: .cancel) { renaming = nil }
            }
        }
    }
}

struct AccountView: View {
    let account: Account
    @ObservedObject private var session: WebSession
    @Environment(\.dismiss) private var dismiss

    init(account: Account) {
        self.account = account
        self.session = SessionCache.shared.session(for: account)
    }

    var body: some View {
        VStack(spacing: 0) {
            if session.progress < 1 {
                ProgressView(value: session.progress)
                    .progressViewStyle(.linear)
            }
            WebViewRepresentable(webView: session.webView)
                .ignoresSafeArea(edges: .bottom)
        }
        .navigationTitle(account.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .bottomBar) {
                Button { session.goBack() } label: { Image(systemName: "chevron.backward") }
                    .disabled(!session.canGoBack)
                Button { session.goForward() } label: { Image(systemName: "chevron.forward") }
                    .disabled(!session.canGoForward)
                Spacer()
                Button { session.goHome() } label: { Label("主页", systemImage: "house") }
                Spacer()
                Button { session.reload() } label: { Image(systemName: "arrow.clockwise") }
                Spacer()
                Button { dismiss() } label: { Label("切换账号", systemImage: "rectangle.stack") }
            }
        }
        .alert("下载", isPresented: Binding(
            get: { session.downloadMessage != nil },
            set: { if !$0 { session.downloadMessage = nil } }
        )) {
            Button("好", role: .cancel) { session.downloadMessage = nil }
        } message: {
            Text(session.downloadMessage ?? "")
        }
        .onReceive(session.webView.publisher(for: \.estimatedProgress)) { value in
            session.progress = value
            session.canGoBack = session.webView.canGoBack
            session.canGoForward = session.webView.canGoForward
        }
    }
}

struct WebViewRepresentable: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
