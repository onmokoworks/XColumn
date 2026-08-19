import SwiftUI
import WebKit

struct WebColumnView: NSViewRepresentable {
    let urlString: String
    let refreshInterval: TimeInterval
    let autoRefresh: Bool
    let reloadToken: UUID
    let backToken: UUID
    let homeToken: UUID
    let homeURL: String
    let onNavigationChange: (String, Bool) -> Void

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
        context.coordinator.onNavigationChange = onNavigationChange
        context.coordinator.requestedURL = urlString
        load(urlString, in: webView)
        context.coordinator.configureTimer(interval: refreshInterval, enabled: autoRefresh)
        return webView
    }
    func updateNSView(_ webView: WKWebView, context: Context) {
        context.coordinator.onNavigationChange = onNavigationChange
        if context.coordinator.requestedURL != urlString {
            context.coordinator.requestedURL = urlString
            load(urlString, in: webView)
        }
        if context.coordinator.reloadToken != reloadToken {
            context.coordinator.reloadToken = reloadToken
            context.coordinator.softRefresh()
        }
        if context.coordinator.backToken != backToken {
            context.coordinator.backToken = backToken
            if webView.canGoBack { webView.goBack() }
        }
        if context.coordinator.homeToken != homeToken {
            context.coordinator.homeToken = homeToken
            context.coordinator.requestedURL = homeURL
            load(homeURL, in: webView)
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
        var backToken = UUID()
        var homeToken = UUID()
        var requestedURL: String?
        var onNavigationChange: ((String, Bool) -> Void)?

        private func reportNavigation(_ webView: WKWebView, url: URL?) {
            guard let value = url?.absoluteString else { return }
            requestedURL = value
            onNavigationChange?(value, webView.canGoBack)
        }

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
            let script = #"""
            (() => {
              if (document.hidden) return 'postponed-hidden';
              const active = document.activeElement;
              if (active && (active.matches('input, textarea, [contenteditable="true"]'))) {
                return 'postponed-input';
              }
              // Never move the timeline while the user is reading older posts.
              const scroller = document.scrollingElement;
              if (scroller && scroller.scrollTop > 80) return 'postponed-reading';

              // X often queues new posts behind a banner. Prefer that over navigation.
              const buttons = [...document.querySelectorAll('[role="button"], button')];
              const newPosts = buttons.find(element => {
                const text = (element.innerText || element.getAttribute('aria-label') || '').trim();
                const english = /(?:show|view).*(?:new\s+)?posts?/i.test(text);
                const japanese = /(?:\d+|[０-９]+)?\s*件の(?:ポスト|ツイート)を表示/.test(text)
                  || /新しい(?:ポスト|ツイート)を表示/.test(text);
                return english || japanese;
              });
              if (newPosts) { newPosts.click(); return 'new-posts'; }

              // Clicking the current X navigation item performs X's soft refresh without
              // destroying the WebView, cookies, or current DOM like a full reload would.
              const path = location.pathname.replace(/\/$/, '') || '/home';
              const currentLink = document.querySelector(`a[href="${path}"]`);
              if (currentLink) { currentLink.click(); return 'navigation'; }

              if (location.hostname.endsWith('x.com') || location.hostname.endsWith('twitter.com')) {
                document.dispatchEvent(new KeyboardEvent('keydown', { key: '.', code: 'Period', bubbles: true }));
                document.dispatchEvent(new KeyboardEvent('keyup', { key: '.', code: 'Period', bubbles: true }));
                return 'period';
              }
              location.reload(); return 'reloaded';
            })();
            """#
            webView.evaluateJavaScript(script) { [weak webView] _, error in if error != nil { webView?.reload() } }
        }
        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            reportNavigation(webView, url: webView.url)
        }
        func webView(_ webView: WKWebView,
                     decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
            reportNavigation(webView, url: navigationAction.request.url)
            return .allow
        }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            reportNavigation(webView, url: webView.url)
            let css = """
            (() => {
              if (document.getElementById('xcolumn-mac-style')) return;
              const style = document.createElement('style'); style.id = 'xcolumn-mac-style';
              style.textContent = `header[role="banner"]{display:none!important}[data-testid="sidebarColumn"]{display:none!important}main[role="main"]>div{width:100%!important;max-width:none!important}`;
              document.head.appendChild(style);
            })();
            """
            webView.evaluateJavaScript(css)
            let instantNewPosts = #"""
            (() => {
              if (window.__xcolumnNewPostsObserver) return;
              const findAndClick = () => {
                const buttons = [...document.querySelectorAll('[role="button"], button')];
                const target = buttons.find(element => {
                  const text = (element.innerText || element.getAttribute('aria-label') || '').trim();
                  return /(?:\d+|[０-９]+|〜|~)?\s*件の(?:ポスト|ツイート)を表示/.test(text)
                    || /新しい(?:ポスト|ツイート)を表示/.test(text)
                    || /(?:show|view).*(?:new\s+)?posts?/i.test(text);
                });
                if (target) target.click();
              };
              let queued = false;
              window.__xcolumnNewPostsObserver = new MutationObserver(() => {
                if (queued) return;
                queued = true;
                requestAnimationFrame(() => { queued = false; findAndClick(); });
              });
              window.__xcolumnNewPostsObserver.observe(document.body, {
                childList: true, subtree: true, characterData: true
              });
              findAndClick();
            })();
            """#
            webView.evaluateJavaScript(instantNewPosts)
        }
    }
}
