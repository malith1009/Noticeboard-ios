import SwiftUI
import WebKit

struct DetectedMenuItem: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let target: String
}

struct WebView: UIViewRepresentable {
    let url: URL
    @Binding var isLoading: Bool
    @Binding var progress: Double
    @Binding var hasError: Bool
    @Binding var canGoBack: Bool
    @Binding var triggerGoBack: Bool
    @Binding var triggerReload: Bool
    @Binding var scrollToAnchor: String?
    @Binding var pendingJS: String?
    @Binding var detectedMenus: [DetectedMenuItem]

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.userContentController.add(context.coordinator, name: "noticeBoardMenuBridge")

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic

        let refreshControl = UIRefreshControl()
        refreshControl.tintColor = UIColor(red: 29/255, green: 78/255, blue: 216/255, alpha: 1.0)
        refreshControl.addTarget(context.coordinator, action: #selector(Coordinator.handleRefresh(_:)), for: .valueChanged)
        webView.scrollView.addSubview(refreshControl)
        context.coordinator.refreshControl = refreshControl

        context.coordinator.observeProgress(webView)
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        if triggerGoBack {
            DispatchQueue.main.async {
                if webView.canGoBack { webView.goBack() }
                self.triggerGoBack = false
            }
        }
        if triggerReload {
            DispatchQueue.main.async {
                self.hasError = false
                webView.load(URLRequest(url: self.url))
                self.triggerReload = false
            }
        }
        if let anchor = scrollToAnchor {
            DispatchQueue.main.async {
                let clean = anchor.replacingOccurrences(of: "'", with: "")
                webView.evaluateJavaScript("var el=document.getElementById('\(clean)');if(el){el.scrollIntoView({behavior:'smooth',block:'start'});}", completionHandler: nil)
                self.scrollToAnchor = nil
            }
        }
        if let js = pendingJS {
            DispatchQueue.main.async {
                webView.evaluateJavaScript(js, completionHandler: nil)
                self.pendingJS = nil
            }
        }
        if context.coordinator.lastLoadedBaseURL != url {
            context.coordinator.lastLoadedBaseURL = url
            webView.load(URLRequest(url: url))
        }
    }

    class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        var parent: WebView
        var refreshControl: UIRefreshControl?
        var progressObservation: NSKeyValueObservation?
        var lastLoadedBaseURL: URL

        init(_ parent: WebView) {
            self.parent = parent
            self.lastLoadedBaseURL = parent.url
        }

        func observeProgress(_ webView: WKWebView) {
            progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] wv, _ in
                DispatchQueue.main.async {
                    self?.parent.progress = wv.estimatedProgress
                    self?.parent.canGoBack = wv.canGoBack
                }
            }
        }

        @objc func handleRefresh(_ sender: UIRefreshControl) {
            if let webView = sender.superview?.superview as? WKWebView {
                parent.hasError = false
                webView.reload()
            } else {
                sender.endRefreshing()
            }
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "noticeBoardMenuBridge",
                  let jsonStr = message.body as? String,
                  let data = jsonStr.data(using: .utf8),
                  let array = try? JSONSerialization.jsonObject(with: data) as? [[String: String]] else {
                return
            }

            let mapped = array.compactMap { dict -> DetectedMenuItem? in
                guard let title = dict["title"], !title.isEmpty else { return nil }
                let href = dict["href"] ?? ""
                let abs = dict["abs"] ?? ""
                let target = href.hasPrefix("#") ? href : abs
                guard !target.isEmpty else { return nil }
                return DetectedMenuItem(title: title, target: target)
            }

            if !mapped.isEmpty {
                DispatchQueue.main.async {
                    self.parent.detectedMenus = mapped
                }
            }
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.parent.isLoading = true
                self.parent.hasError = false
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.parent.isLoading = false
                self.parent.canGoBack = webView.canGoBack
                self.refreshControl?.endRefreshing()
            }

            let js = """
            (function(){try{
              function scanMenus(){
                var seen={};var items=[];
                var links=document.querySelectorAll('header nav a, header a, nav a, .menu a');
                for(var i=0;i<links.length;i++){
                  var a=links[i];
                  var title=(a.innerText||a.textContent||'').replace(/\\s+/g,' ').trim();
                  var href=a.getAttribute('href')||'';
                  if(!title||title.length<2||title.length>40) continue;
                  if(title.toLowerCase().indexOf('skip to')!==-1) continue;
                  if(!href||href==='#'||href.indexOf('javascript:')===0) continue;
                  var abs=a.href||href;
                  var key=title.toLowerCase()+'|'+abs;
                  if(seen[key]) continue;
                  seen[key]=true;
                  items.push({title:title,href:href,abs:abs});
                }
                if(items.length>0&&window.webkit&&window.webkit.messageHandlers.noticeBoardMenuBridge){
                  window.webkit.messageHandlers.noticeBoardMenuBridge.postMessage(JSON.stringify(items));
                }
              }
              scanMenus();
              setTimeout(scanMenus,900);
              if(!window.__nbObserver){
                var nav=document.querySelector('header, nav');
                if(nav){
                  window.__nbObserver=new MutationObserver(function(){scanMenus();});
                  window.__nbObserver.observe(nav,{childList:true,subtree:true});
                }
              }
            }catch(e){}})();
            """
            webView.evaluateJavaScript(js)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            handleError(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            handleError(error)
        }

        private func handleError(_ error: Error) {
            if (error as NSError).code == NSURLErrorCancelled { return }
            DispatchQueue.main.async {
                self.parent.isLoading = false
                self.parent.hasError = true
                self.refreshControl?.endRefreshing()
            }
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let targetUrl = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            let urlString = targetUrl.absoluteString
            if urlString.hasPrefix("tel:") || urlString.hasPrefix("mailto:")
                || urlString.hasPrefix("whatsapp:") || urlString.contains("wa.me/")
                || urlString.contains("api.whatsapp.com") {
                UIApplication.shared.open(targetUrl)
                decisionHandler(.cancel)
                return
            }

            if let host = targetUrl.host, host.contains("noticeboard.lk") {
                decisionHandler(.allow)
                return
            }

            if navigationAction.navigationType == .linkActivated {
                UIApplication.shared.open(targetUrl)
                decisionHandler(.cancel)
                return
            }

            decisionHandler(.allow)
        }
    }
}
