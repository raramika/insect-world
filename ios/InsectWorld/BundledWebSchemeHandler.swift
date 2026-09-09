import Foundation
import UniformTypeIdentifiers
import WebKit

/// 通过同源自定义协议提供离线资源。ES modules 在 `file://` 下会被 WebKit 的
/// 跨域规则拦截；稳定 origin 让入口、动态分包与 WebGL 都按正常站点方式运行。
final class BundledWebSchemeHandler: NSObject, WKURLSchemeHandler {
    static let scheme = "insect-world"

    private let rootURL: URL
    private let cache = NSCache<NSURL, NSData>()

    init(rootURL: URL) {
        self.rootURL = rootURL.standardizedFileURL
    }

    func webView(_ webView: WKWebView, start urlSchemeTask: any WKURLSchemeTask) {
        guard let requestURL = urlSchemeTask.request.url,
              let fileURL = resolvedFileURL(for: requestURL) else {
            urlSchemeTask.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        let key = fileURL as NSURL
        let data: Data
        if let cached = cache.object(forKey: key) {
            data = cached as Data
        } else if let loaded = try? Data(contentsOf: fileURL, options: .mappedIfSafe) {
            data = loaded
            cache.setObject(loaded as NSData, forKey: key, cost: loaded.count)
        } else {
            urlSchemeTask.didFailWithError(URLError(.fileDoesNotExist))
            return
        }

        let response = URLResponse(
            url: requestURL,
            mimeType: mimeType(for: fileURL),
            expectedContentLength: data.count,
            textEncodingName: fileURL.pathExtension == "html" || fileURL.pathExtension == "js" ? "utf-8" : nil
        )
        urlSchemeTask.didReceive(response)
        urlSchemeTask.didReceive(data)
        urlSchemeTask.didFinish()
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: any WKURLSchemeTask) {}

    private func resolvedFileURL(for requestURL: URL) -> URL? {
        var path = requestURL.path.removingPercentEncoding ?? requestURL.path
        if path.isEmpty || path == "/" { path = "/index.html" }
        let candidate = rootURL.appending(path: String(path.dropFirst())).standardizedFileURL
        guard candidate.path.hasPrefix(rootURL.path + "/") else { return nil }
        return candidate
    }

    private func mimeType(for fileURL: URL) -> String {
        if let type = UTType(filenameExtension: fileURL.pathExtension),
           let mimeType = type.preferredMIMEType {
            return mimeType
        }
        return switch fileURL.pathExtension {
        case "js": "text/javascript"
        case "css": "text/css"
        case "json": "application/json"
        default: "application/octet-stream"
        }
    }
}
