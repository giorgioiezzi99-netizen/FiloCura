import SwiftUI

enum FiloDirectionsChoice: String, CaseIterable, Identifiable {
    case google = "Google Maps"
    case browser = "Browser"
    case apple = "Mappe Apple"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .google: "globe"
        case .browser: "safari"
        case .apple: "map"
        }
    }
}

enum FiloDirections {
    static func open(_ choice: FiloDirectionsChoice, destination: String, openURL: OpenURLAction) {
        let query = destination.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }

        switch choice {
        case .google:
            if let url = normalizedURL(from: query), isGoogleMapURL(url) {
                openURL(url)
                return
            }

            if let appURL = googleMapsAppURL(for: query) {
                openURL(appURL) { accepted in
                    if !accepted, let webURL = googleMapsWebURL(for: query) {
                        openURL(webURL)
                    }
                }
            } else if let webURL = googleMapsWebURL(for: query) {
                openURL(webURL)
            }

        case .browser:
            if let url = normalizedURL(from: query), ["http", "https"].contains(url.scheme?.lowercased()) {
                openURL(url)
            } else if let webURL = googleMapsWebURL(for: query) {
                openURL(webURL)
            }

        case .apple:
            if let url = normalizedURL(from: query), isAppleMapURL(url) {
                openURL(url)
            } else if let url = appleMapsURL(for: query) {
                openURL(url)
            }
        }
    }

    static func normalizedURL(from text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let url = URL(string: trimmed), url.scheme != nil {
            return url
        }

        let lowered = trimmed.lowercased()
        if lowered.hasPrefix("www.") ||
            lowered.hasPrefix("maps.") ||
            lowered.contains("google.com/maps") ||
            lowered.contains("maps.google.") ||
            lowered.contains("maps.app.goo.gl") ||
            lowered.contains("goo.gl/maps") ||
            lowered.contains("maps.apple.com") {
            return URL(string: "https://\(trimmed)")
        }

        return nil
    }

    static func appleMapsURL(for query: String) -> URL? {
        var components = URLComponents(string: "https://maps.apple.com/")
        components?.queryItems = [URLQueryItem(name: "q", value: query)]
        return components?.url
    }

    static func googleMapsWebURL(for query: String) -> URL? {
        var components = URLComponents(string: "https://www.google.com/maps/search/")
        components?.queryItems = [
            URLQueryItem(name: "api", value: "1"),
            URLQueryItem(name: "query", value: query)
        ]
        return components?.url
    }

    static func googleMapsAppURL(for query: String) -> URL? {
        let allowed = CharacterSet.urlQueryAllowed.subtracting(CharacterSet(charactersIn: "&=?+"))
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
        return URL(string: "comgooglemaps://?q=\(encoded)")
    }

    static func isMapURL(_ url: URL) -> Bool {
        let scheme = url.scheme?.lowercased()

        return scheme == "maps" ||
            scheme == "comgooglemaps" ||
            isAppleMapURL(url) ||
            isGoogleMapURL(url)
    }

    static func isAppleMapURL(_ url: URL) -> Bool {
        let host = url.host?.lowercased() ?? ""
        return url.scheme?.lowercased() == "maps" || host == "maps.apple.com"
    }

    static func isGoogleMapURL(_ url: URL) -> Bool {
        let scheme = url.scheme?.lowercased()
        let host = url.host?.lowercased() ?? ""
        let path = url.path.lowercased()
        return scheme == "comgooglemaps" ||
            host == "maps.app.goo.gl" ||
            (host == "goo.gl" && path.hasPrefix("/maps")) ||
            isGoogleHost(host)
    }

    private static func isGoogleHost(_ host: String) -> Bool {
        guard !host.isEmpty else { return false }
        return host == "google.com" ||
            host.hasSuffix(".google.com") ||
            host == "google.it" ||
            host.hasSuffix(".google.it")
    }
}
