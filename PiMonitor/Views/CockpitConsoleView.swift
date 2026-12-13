import SwiftUI
import WebKit
import AppKit

struct CockpitConsoleView: View {
    let url: URL
    @Environment(\.dismiss) private var dismiss
    @State private var reloadID = 0
    @State private var isLoading = true
    @State private var loadFailed = false

    var body: some View {
        NavigationStack {
            ZStack {
                CockpitWebView(url: url, reloadID: reloadID,
                               isLoading: $isLoading, loadFailed: $loadFailed)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if isLoading {
                    ProgressView("Завантаження Cockpit…")
                        .padding(18)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                } else if loadFailed {
                    ContentUnavailableView(
                        "Не вдалося відкрити Cockpit",
                        systemImage: "network.slash",
                        description: Text("Перевірте Tailscale, адресу Cockpit і доступність Raspberry Pi.")
                    )
                }
            }
            .navigationTitle("Cockpit")
            .toolbar {
                ToolbarItem(placement: .automatic) {
                    Button("Готово") { dismiss() }
                }
                ToolbarItem(placement: .automatic) {
                    Button {
                        loadFailed = false
                        isLoading = true
                        reloadID += 1
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .accessibilityLabel("Оновити Cockpit")
                }
            }
        }
        .frame(minWidth: 900, minHeight: 620)
        .tint(.blue)
    }
}

private struct CockpitWebView: NSViewRepresentable {
    let url: URL
    let reloadID: Int
    @Binding var isLoading: Bool
    @Binding var loadFailed: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(host: url.host ?? "", isLoading: $isLoading, loadFailed: $loadFailed)
    }

    func makeNSView(context: Context) -> WKWebView {
        let webView = WKWebView()
        webView.navigationDelegate = context.coordinator
        context.coordinator.lastURL = url
        context.coordinator.lastReloadID = reloadID
        webView.load(URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30))
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        guard context.coordinator.lastURL != url || context.coordinator.lastReloadID != reloadID else { return }
        context.coordinator.lastURL = url
        context.coordinator.lastReloadID = reloadID
        webView.load(URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30))
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        let host: String
        @Binding var isLoading: Bool
        @Binding var loadFailed: Bool
        var lastURL: URL?
        var lastReloadID = 0

        init(host: String, isLoading: Binding<Bool>, loadFailed: Binding<Bool>) {
            self.host = host.lowercased()
            _isLoading = isLoading
            _loadFailed = loadFailed
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            isLoading = true
            loadFailed = false
        }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { isLoading = false }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            isLoading = false
            loadFailed = true
        }
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            isLoading = false
            loadFailed = true
        }
        func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                     decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
            if let response = navigationResponse.response as? HTTPURLResponse,
               response.url?.host?.lowercased() == host,
               response.statusCode >= 400 {
                isLoading = false
                loadFailed = true
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let target = navigationAction.request.url, let scheme = target.scheme?.lowercased() else {
                decisionHandler(.cancel)
                return
            }
            if scheme == "https", target.host?.lowercased() == host {
                decisionHandler(.allow)
            } else if scheme == "https" {
                NSWorkspace.shared.open(target)
                decisionHandler(.cancel)
            } else if scheme == "about", target.absoluteString == "about:blank" {
                decisionHandler(.allow)
            } else {
                decisionHandler(.cancel)
            }
        }
    }
}
