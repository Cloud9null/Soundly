import Foundation

enum LyricsLookup {
    struct Match: Decodable, Identifiable, Sendable {
        let id: Int
        let trackName: String
        let artistName: String
        let albumName: String?
        let duration: Double?
        let instrumental: Bool?
        let plainLyrics: String?
        let syncedLyrics: String?

        var hasTimedLyrics: Bool { syncedLyrics?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false }

        var usable: Bool {
            instrumental != true && (hasTimedLyrics || plainLyrics?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
        }
    }

    enum LookupError: LocalizedError {
        case unavailable, tooLarge, missingTitle
        var errorDescription: String? {
            switch self {
            case .unavailable: "LRCLIB is unavailable. Try again or paste the lyrics."
            case .tooLarge: "The LRCLIB response was too large."
            case .missingTitle: "This song has no title to search for."
            }
        }
    }

    private final class RedirectPolicy: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }

    static func trackID(from text: String) -> Int? {
        guard let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme == "https", ["lrclib.net", "www.lrclib.net"].contains(url.host?.lowercased() ?? ""),
              url.user == nil, url.password == nil, url.port == nil else { return nil }
        let components = url.path.split(separator: "/")
        guard components.count == 2, components[0] == "tracks", let id = Int(components[1]), id > 0 else { return nil }
        return id
    }

    static func search(title: String, artist: String, duration: Double) async throws -> [Match] {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { throw LookupError.missingTitle }
        var query = [URLQueryItem(name: "track_name", value: String(title.prefix(250)))]
        if !artist.isEmpty && artist != "Unknown Artist" {
            query.append(URLQueryItem(name: "artist_name", value: String(artist.prefix(250))))
        }
        guard let bytes = try await request(path: "/api/search", query: query) else { return [] }
        let matches = try JSONDecoder().decode([Match].self, from: bytes).filter(\.usable)
        func rank(_ match: Match) -> Int {
            let distance = match.duration.map { abs($0 - duration) } ?? .infinity
            let durationMatch = duration.isFinite && duration > 0 && distance <= 2
            return (durationMatch ? 2 : 0) + (match.hasTimedLyrics ? 1 : 0)
        }
        return Array(matches.sorted {
            rank($0) == rank($1) ? $0.id < $1.id : rank($0) > rank($1)
        }.prefix(20))
    }

    static func lookup(_ id: Int) async throws -> [Match] {
        guard let bytes = try await request(path: "/api/get/\(id)", query: []) else { return [] }
        let match = try JSONDecoder().decode(Match.self, from: bytes)
        return match.usable ? [match] : []
    }

    private static func request(path: String, query: [URLQueryItem]) async throws -> Data? {
        var target = URLComponents()
        target.scheme = "https"
        target.host = "lrclib.net"
        target.path = path
        target.queryItems = query.isEmpty ? nil : query
        // LRCLIB decodes form-style query values, where a literal plus sign must be escaped.
        if let encodedQuery = target.percentEncodedQuery {
            target.percentEncodedQuery = encodedQuery.replacingOccurrences(of: "+", with: "%2B")
        }
        guard let url = target.url else { throw LookupError.unavailable }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 12
        configuration.timeoutIntervalForResource = 18
        let session = URLSession(configuration: configuration, delegate: RedirectPolicy(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        var request = URLRequest(url: url)
        request.setValue("Soundly/0.17.0 (iOS)", forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (bytes, response) = try await session.bytes(for: request)
        guard let status = (response as? HTTPURLResponse)?.statusCode else { throw LookupError.unavailable }
        if status == 404 { return nil }
        guard status == 200 else { throw LookupError.unavailable }

        let maximum = 3 * 1_048_576
        guard response.expectedContentLength <= maximum else { throw LookupError.tooLarge }
        var body = Data()
        for try await byte in bytes {
            guard body.count < maximum else { throw LookupError.tooLarge }
            body.append(byte)
        }
        return body
    }
}
