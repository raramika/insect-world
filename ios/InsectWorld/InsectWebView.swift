import SwiftUI
import WebKit

struct InsectWebView: UIViewRepresentable {
    let model: AppModel

    func makeCoordinator() -> Coordinator {
        Coordinator(model: model)
    }

    func makeUIView(context: Context) -> WKWebView {
        let webView = model.webView
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.configuration.userContentController.add(context.coordinator, name: "insectWorld")

        #if DEBUG
        // 模拟器截图需要保留 WebGL 绘制缓冲；Release 关闭以节省真机显存。
        let entry = "\(BundledWebSchemeHandler.scheme)://app/index.html?pdb=1"
        #else
        let entry = "\(BundledWebSchemeHandler.scheme)://app/index.html"
        #endif
        guard Bundle.main.url(forResource: "WebApp", withExtension: nil) != nil,
              let indexURL = URL(string: entry) else {
            model.isLoading = false
            model.errorMessage = "App 内缺少离线图鉴资源，请重新安装。"
            return webView
        }

        webView.load(URLRequest(url: indexURL))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "insectWorld")
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        private let model: AppModel

        init(model: AppModel) {
            self.model = model
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            model.isLoading = false
            model.errorMessage = nil
        }

        func webView(
            _ webView: WKWebView,
            didFail navigation: WKNavigation!,
            withError error: any Error
        ) {
            model.isLoading = false
            model.errorMessage = error.localizedDescription
        }

        func webView(
            _ webView: WKWebView,
            didFailProvisionalNavigation navigation: WKNavigation!,
            withError error: any Error
        ) {
            model.isLoading = false
            model.errorMessage = error.localizedDescription
        }

        nonisolated func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            Task { @MainActor [model, message] in
                guard let payload = message.body as? [String: Any],
                      let type = payload["type"] as? String else { return }
                if type == "ready" {
                    model.webContentBecameReady()
                    return
                }
                guard type == "species",
                      let id = payload["id"] as? String,
                      let name = payload["name"] as? String else { return }
                model.updateSpecies(id: id, name: name)
            }
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.cancel)
                return
            }
            if let entryURL = Self.offlineEntryURL(for: url) {
                // 网页版的 /s/<id>/ 是 SEO 静态壳页；iOS 只保留两份入口 HTML，
                // 将路由还原为入口 + ?s=，既保持语言切换，也避免打包 126 份重复壳页。
                model.isLoading = true
                webView.load(URLRequest(url: entryURL))
                decisionHandler(.cancel)
                return
            }
            let isExternalWebURL = url.scheme == "http" || url.scheme == "https"
            if isExternalWebURL {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
            } else if url.scheme == BundledWebSchemeHandler.scheme {
                decisionHandler(.allow)
            } else {
                // 离线图鉴不加载任意协议的导航，避免被页面或广告跳转带离 App。
                decisionHandler(.cancel)
            }
        }

        static func offlineEntryURL(for url: URL) -> URL? {
            guard url.scheme == BundledWebSchemeHandler.scheme,
                  url.host == "app" else { return nil }

            let parts = url.path.split(separator: "/").map(String.init)
            let entryPath: String
            let speciesID: String
            if parts.count == 2, parts[0] == "s", !parts[1].isEmpty {
                entryPath = "/index.html"
                speciesID = parts[1]
            } else if parts.count == 3, parts[0] == "en", parts[1] == "s", !parts[2].isEmpty {
                entryPath = "/en/index.html"
                speciesID = parts[2]
            } else {
                return nil
            }

            var components = URLComponents()
            components.scheme = BundledWebSchemeHandler.scheme
            components.host = "app"
            components.path = entryPath
            components.queryItems = [URLQueryItem(name: "s", value: speciesID)]
            return components.url
        }
    }
}
