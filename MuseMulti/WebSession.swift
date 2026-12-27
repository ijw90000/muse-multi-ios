import Foundation
import WebKit
import UIKit

/// 一个账号一个会话：WKWebsiteDataStore(forIdentifier:) 给每个账号独立的
/// cookie / localStorage / IndexedDB / cache 持久存储（iOS 17+），
/// 对应安卓版每槽位独立进程 + WebView.setDataDirectorySuffix("accN")。
@MainActor
final class WebSession: NSObject, ObservableObject {
    static let home = URL(string: "https://muse.ai/")!

    let account: Account
    let webView: WKWebView
    @Published var progress: Double = 0
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var downloadMessage: String?

    private var downloadDestinations: [ObjectIdentifier: URL] = [:]

    init(account: Account) {
        self.account = account
        let config = WKWebViewConfiguration()
        config.websiteDataStore = WKWebsiteDataStore(forIdentifier: account.id)
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.preferences.javaScriptCanOpenWindowsAutomatically = true
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        self.webView = WKWebView(frame: .zero, configuration: config)
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.customUserAgent = nil
        webView.load(URLRequest(url: Self.home))
    }

    func goHome() { webView.load(URLRequest(url: Self.home)) }
    func reload() { webView.reload() }
    func goBack() { webView.goBack() }
    func goForward() { webView.goForward() }

    /// 删除账号时清掉该账号的全部网站数据，其他账号不受影响。
    static func clearData(for account: Account) {
        WKWebsiteDataStore.remove(forIdentifier: account.id) { _ in }
    }
}

extension WebSession: WKNavigationDelegate {
    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow); return
        }
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download); return
        }
        let scheme = url.scheme?.lowercased() ?? ""
        if scheme == "http" || scheme == "https" || scheme == "about" || scheme == "blob" || scheme == "data" {
            decisionHandler(.allow)
        } else {
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
        }
    }

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if navigationResponse.canShowMIMEType {
            decisionHandler(.allow)
        } else {
            decisionHandler(.download)
        }
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        progress = 1
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        progress = max(progress, 0.1)
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
    }
}

extension WebSession: WKUIDelegate {
    // target=_blank / window.open 在同一账号窗口内打开，保持隔离
    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url {
            webView.load(URLRequest(url: url))
        }
        return nil
    }
}

extension WebSession: WKDownloadDelegate {
    func download(_ download: WKDownload,
                  decideDestinationUsing response: URLResponse,
                  suggestedFilename: String,
                  completionHandler: @escaping (URL?) -> Void) {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        var dest = docs.appendingPathComponent(suggestedFilename)
        var n = 1
        while FileManager.default.fileExists(atPath: dest.path) {
            let ext = dest.pathExtension
            let base = dest.deletingPathExtension().lastPathComponent
            dest = docs.appendingPathComponent(ext.isEmpty ? "\(base)-\(n)" : "\(base)-\(n).\(ext)")
            n += 1
        }
        downloadDestinations[ObjectIdentifier(download)] = dest
        completionHandler(dest)
    }

    func downloadDidFinish(_ download: WKDownload) {
        if let dest = downloadDestinations.removeValue(forKey: ObjectIdentifier(download)) {
            downloadMessage = "已下载：\(dest.lastPathComponent)（文件 App → 我的 iPhone → 大明Muse多开）"
        }
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        downloadDestinations.removeValue(forKey: ObjectIdentifier(download))
        downloadMessage = "下载失败：\(error.localizedDescription)"
    }
}

/// 账号会话缓存：切换账号不销毁窗口，回来还是原页面（近似安卓独立进程常驻）。
@MainActor
final class SessionCache {
    static let shared = SessionCache()
    private var sessions: [UUID: WebSession] = [:]

    func session(for account: Account) -> WebSession {
        if let existing = sessions[account.id] { return existing }
        let created = WebSession(account: account)
        sessions[account.id] = created
        return created
    }

    func discard(_ account: Account) {
        sessions.removeValue(forKey: account.id)
    }
}
