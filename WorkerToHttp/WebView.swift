//
//  WebView.swift
//  WorkerToHttp
//
//  Created by Callum Skeet on 31/7/2025.
//

import SwiftUI
import WebKit

extension URL {
    static let workerSite = URL(
        string: "https://worker-to-http.cskeet.workers.dev/"
    )!
    static let workerSiteCustom = URL(
        string: "static://worker-to-http.cskeet.workers.dev/"
    )!
    static let fastmail = URL(string: "https://dogfoodapp.fastmail.com/")!
    static let fastmailCustom = URL(
        string: "static://dogfoodapp.fastmail.com/"
    )!
}

struct WebView: UIViewRepresentable {
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let coordinator = context.coordinator
        let config = WKWebViewConfiguration()
        let pool = WKProcessPool()
        let selector = NSSelectorFromString("_registerURLSchemeAsSecure:")
        pool.perform(selector, with: NSString(string: "api"))
        config.processPool = pool
        config.applicationNameForUserAgent = "FastMail/ios/4.0.0"
        config.setValue(true, forKey: "allowUniversalAccessFromFileURLs")
        for (scheme, handler) in coordinator.schemeHandlers {
            config.setURLSchemeHandler(handler, forURLScheme: scheme)
        }
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.allowsBackForwardNavigationGestures = true
        webView.isInspectable = true

        webView.navigationDelegate = coordinator.navigationDelegate
        webView.uiDelegate = coordinator.uiDelegate

        webView.load(URLRequest(url: .fastmail))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        // stub
    }

    class Coordinator {
        let navigationDelegate = NavigationDelegate()
        let uiDelegate = UIDelegate()
        let schemeHandlers: [String: any WKURLSchemeHandler] = [
            "api": ApiURLSchemeHandler(),
            "static": AssetURLSchemeHandler(),
        ]
    }
}

extension WebView.Coordinator {
    struct HelloResponse: Codable {
        var message: String
    }

    class ApiURLSchemeHandler: NSObject, WKURLSchemeHandler {
        func webView(
            _ webView: WKWebView,
            start urlSchemeTask: any WKURLSchemeTask
        ) {
            Task {
                let request = urlSchemeTask.request
                guard let requestUrl = request.url else { return }

                let requestPath = requestUrl.absoluteString
                print("Will handle custom scheme for: \(requestPath)")
                let content = HelloResponse(message: "hello")
                let encoded = try! JSONEncoder().encode(content)
                let response = HTTPURLResponse(
                    url: requestUrl,
                    statusCode: 200,
                    httpVersion: "1.1",
                    headerFields: [
                        "Content-Type": "application/json;charset=utf-8",
                        "Content-Length": "\(encoded.count)",
                        "Access-Control-Allow-Origin": "*",
                    ],
                )!
                urlSchemeTask.didReceive(response)
                urlSchemeTask.didReceive(encoded)
                urlSchemeTask.didFinish()
            }
        }

        func webView(
            _ webView: WKWebView,
            stop urlSchemeTask: any WKURLSchemeTask
        ) {
            // stub
        }
    }
}

extension WebView.Coordinator {
    class AssetURLSchemeHandler: NSObject, WKURLSchemeHandler {
        func webView(
            _ webView: WKWebView,
            start urlSchemeTask: any WKURLSchemeTask
        ) {
            Task {
                let request = urlSchemeTask.request
                guard let requestUrl = request.url else { return }

                let requestPath = requestUrl.absoluteString
                print("Will handle custom scheme for: \(requestPath)")
                var components = URLComponents()
                components.scheme = "https"
                components.host = requestUrl.host()
                components.path = requestUrl.path()
                components.query = requestUrl.query()
                
                guard let httpsUrl = components.url else {
                    urlSchemeTask.didFailWithError(
                        NSError(
                            domain: "com.fastmailteam.WorkerToHTTP",
                            code: 87
                        )
                    )
                    return
                }
                let httpsRequest = URLRequest(url: httpsUrl)
                guard
                    let (result, urlResponse) = try? await URLSession.shared
                        .data(
                            for: httpsRequest
                        ),
                    let httpResponse = urlResponse as? HTTPURLResponse
                else {
                    print(
                        "Failed to fetch: \(httpsRequest.url?.absoluteString ?? "No URL")"
                    )
                    urlSchemeTask.didFailWithError(
                        NSError(
                            domain: "com.fastmailteam.WorkerToHTTP",
                            code: 88
                        )
                    )
                    return
                }
                guard
                    let headers = httpResponse.allHeaderFields as? [String: String],
                    let response = HTTPURLResponse(
                        url: components.url!,
                        statusCode: httpResponse.statusCode,
                        httpVersion: "1.1",
                        headerFields: headers,
                    )
                else {
                    urlSchemeTask.didFailWithError(
                        NSError(
                            domain: "com.fastmailteam.WorkerToHTTP",
                            code: 89
                        )
                    )
                    return
                }
                urlSchemeTask.didReceive(response)
                urlSchemeTask.didReceive(result)
                urlSchemeTask.didFinish()
            }
        }

        func webView(
            _ webView: WKWebView,
            stop urlSchemeTask: any WKURLSchemeTask
        ) {
            // stub
        }

    }
}

extension WebView.Coordinator {
    class NavigationDelegate: NSObject, WKNavigationDelegate {
        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction
        ) async -> WKNavigationActionPolicy {
            print("sending policy for url:")
            print(navigationAction.request.url?.absoluteString ?? "No URL")
            return .allow
        }

        func webView(
            _ webView: WKWebView,
            didFail navigation: WKNavigation!,
            withError error: any Error
        ) {
            let error = error as NSError
            print(
                "Failed navigation for: \(error.userInfo["NSErrorFailingURLStringKey"] ?? "No URL")"
            )
        }

        func webView(
            _ webView: WKWebView,
            didFailProvisionalNavigation navigation: WKNavigation!,
            withError error: any Error
        ) {
            let error = error as NSError
            print(
                "Failed provisional navigation for: \(error.userInfo["NSErrorFailingURLStringKey"] ?? "No URL")"
            )
        }
    }
}

extension WebView.Coordinator {
    class UIDelegate: NSObject, WKUIDelegate {
        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            print(
                "createWebViewWith: \(navigationAction.request.url?.absoluteString ?? "No URL")"
            )
            return nil
        }
    }
}
