import Foundation

struct URLCleaner {
    let rules: [RemoveParamRule]
    
    func clean(_ urlString: String) -> String? {
        guard let url = URL(string: urlString),
              let scheme = url.scheme?.lowercased(),
              (scheme == "http" || scheme == "https"),
              url.host != nil,
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else { return nil }
        
        guard let queryItems = components.queryItems, !queryItems.isEmpty else {
            return nil
        }
        
        let host = url.host?.lowercased() ?? ""
        
        // Separate applicable rules
        let exceptions = rules.filter { $0.isException && $0.domainApplies(to: host) }
        let removals = rules.filter { !$0.isException && $0.domainApplies(to: host) }
        
        var cleaned: [URLQueryItem] = []
        var didRemove = false
        
        for item in queryItems {
            let shouldRemove = removals.contains { rule in
                rule.matcher.matches(item.name, value: item.value)
            }
            
            let isExcepted = exceptions.contains { rule in
                rule.matcher.matches(item.name, value: item.value)
            }
            
            if shouldRemove && !isExcepted {
                didRemove = true
            } else {
                cleaned.append(item)
            }
        }
        
        guard didRemove else { return nil }
        
        components.queryItems = cleaned.isEmpty ? nil : cleaned
        return components.url?.absoluteString ?? components.string
    }

    func cleanHTML(_ html: String) -> (html: String, lastCleanedURL: String)? {
        guard let pattern = try? NSRegularExpression(pattern: #"https?://[^\s<>"']+"#, options: .caseInsensitive)
        else { return nil }

        // Work on URL tokens without rendering untrusted HTML or fetching its resources.
        let result = NSMutableString(string: html)
        var lastCleanedURL: String?
        for match in pattern.matches(in: html, range: NSRange(html.startIndex..., in: html)).reversed() {
            let token = (html as NSString).substring(with: match.range)
            let url = CFXMLCreateStringByUnescapingEntities(nil, token as CFString, nil) as String
            if let cleaned = clean(url) {
                let escaped = CFXMLCreateStringByEscapingEntities(nil, cleaned as CFString, nil) as String
                result.replaceCharacters(in: match.range, with: escaped)
                lastCleanedURL = cleaned
            }
        }

        guard let lastCleanedURL else { return nil }
        return (result as String, lastCleanedURL)
    }
}
