import SwiftUI
import WebKit

struct WebColumnView: NSViewRepresentable {
    let urlString: String
    let refreshInterval: TimeInterval
    let autoRefresh: Bool
    let reloadToken: UUID

    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.preferences.isElementFullscreenEnabled = true
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.allowsMagnification = true
        webView.customUserAgent = Self.desktopUserAgent
        context.coordinator.webView = webView
        context.coordinator.requestedURL = urlString
        load(urlString, in: webView)
        context.coordinator.configureTimer(interval: refreshInterval, enabled: autoRefresh)
        return webView
    }
    func updateNSView(_ webView: WKWebView, context: Context) {
        if context.coordinator.requestedURL != urlString {
            context.coordinator.requestedURL = urlString
            load(urlString, in: webView)
        }
        if context.coordinator.reloadToken != reloadToken {
            context.coordinator.reloadToken = reloadToken
            context.coordinator.softRefresh()
        }
        context.coordinator.configureTimer(interval: refreshInterval, enabled: autoRefresh)
    }
    static func dismantleNSView(_ webView: WKWebView, coordinator: Coordinator) {
        coordinator.timer?.invalidate(); webView.stopLoading()
    }
    private func load(_ value: String, in webView: WKWebView) {
        guard let url = URL(string: value) else { return }
        webView.load(URLRequest(url: url))
    }
    private static let desktopUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"

    final class Coordinator: NSObject, WKNavigationDelegate {
        weak var webView: WKWebView?
        var timer: Timer?
        var timerInterval: TimeInterval = 0
        var timerEnabled = false
        var reloadToken = UUID()
        var requestedURL: String?

        func configureTimer(interval: TimeInterval, enabled: Bool) {
            guard interval != timerInterval || enabled != timerEnabled else { return }
            timer?.invalidate(); timerInterval = interval; timerEnabled = enabled
            guard enabled else { return }
            timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.softRefresh() }
            }
        }
        @MainActor func softRefresh() {
            guard let webView, !webView.isLoading else { return }
            let script = """
            (() => {
              const links = ['[data-testid="AppTabBar_Home_Link"]','a[href="/home"]','[aria-label="Home"]'];
              const button = links.map(s => document.querySelector(s)).find(Boolean);
              if (button && location.pathname === '/home') { button.click(); return 'clicked'; }
              location.reload(); return 'reloaded';
            })();
            """
            webView.evaluateJavaScript(script) { [weak webView] _, error in if error != nil { webView?.reload() } }
        }
        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            requestedURL = webView.url?.absoluteString
        }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            requestedURL = webView.url?.absoluteString
            let css = """
            (() => {
              if (document.getElementById('xcolumn-mac-style')) return;
              const style = document.createElement('style'); style.id = 'xcolumn-mac-style';
              style.textContent = `header[role="banner"]{display:none!important}[data-testid="sidebarColumn"]{display:none!important}main[role="main"]>div{width:100%!important;max-width:none!important}`;
              document.head.appendChild(style);
            })();
            """
            webView.evaluateJavaScript(css)
        }
    }
}
