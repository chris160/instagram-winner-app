import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Reads the posts and comments of the professional account that owns the token.
struct InstagramAPI: Sendable {
    struct Account: Decodable, Sendable {
        let username: String
    }

    struct Post: Decodable, Identifiable, Sendable {
        let id: String
        let caption: String?
        let timestamp: String
        /// Instagram's own total, which also counts replies.
        let commentsCount: Int?
    }

    enum Failure: Error, Equatable {
        /// The token is expired, incomplete or of the wrong kind. Carries Instagram's answer.
        case tokenRejected(String)
        case api(String)
        case unexpectedResponse
    }

    let token: String
    /// Replaced in checks, so that they don't need the network.
    var load: @Sendable (URL) async throws -> Data = { url in
        try await URLSession.shared.data(from: url).0
    }

    private static let host = "graph.instagram.com"
    private static let version = "v26.0"

    func account() async throws -> Account {
        try await get(url("me", ["fields": "username"]))
    }

    func recentPosts() async throws -> [Post] {
        let page: Page<Post> = try await get(
            url("me/media", ["fields": "id,caption,timestamp,comments_count", "limit": "25"])
        )
        return page.data
    }

    /// The username behind every top-level comment on a post, repeats included.
    /// Replies to other comments are not returned by Instagram here.
    func commenters(postID: String) async throws -> [String] {
        struct Comment: Decodable { let username: String? }

        var usernames: [String] = []
        var next: URL? = url("\(postID)/comments", ["fields": "username", "limit": "50"])
        while let current = next {
            try Task.checkCancellation()
            let page: Page<Comment> = try await get(current)
            // A missing name would silently leave someone out of the draw.
            let names = page.data.compactMap(\.username)
            guard names.count == page.data.count else { throw Failure.unexpectedResponse }
            usernames += names

            next = page.paging?.next
            // The next link carries the token, so it must stay on Instagram's host.
            if let next, next.host != Self.host || next.scheme != "https" || next == current {
                throw Failure.unexpectedResponse
            }
        }
        return usernames
    }

    /// Returns a token valid for another 60 days. Works once the token is a day old.
    func refreshedToken() async throws -> String {
        struct Response: Decodable { let accessToken: String }
        let response: Response = try await get(
            url("refresh_access_token", ["grant_type": "ig_refresh_token"], versioned: false)
        )
        return response.accessToken
    }

    /// Removes the spaces and line breaks that copying a token can add.
    static func cleanToken(_ text: String) -> String {
        text.filter { !$0.isWhitespace }
    }

    private struct Page<Item: Decodable>: Decodable {
        struct Paging: Decodable { let next: URL? }
        let data: [Item]
        let paging: Paging?
    }

    private struct ErrorResponse: Decodable {
        struct Details: Decodable {
            let message: String
            let code: Int?
        }
        let error: Details
    }

    private func url(_ path: String, _ query: [String: String], versioned: Bool = true) -> URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = Self.host
        components.path = versioned ? "/\(Self.version)/\(path)" : "/\(path)"
        components.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
            + [URLQueryItem(name: "access_token", value: token)]
        // URLComponents leaves "+" as it is, and servers read that as a space.
        components.percentEncodedQuery = components.percentEncodedQuery?
            .replacingOccurrences(of: "+", with: "%2B")
        return components.url!
    }

    private func get<Response: Decodable>(_ url: URL) async throws -> Response {
        let data = try await load(url)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        if let failure = try? decoder.decode(ErrorResponse.self, from: data) {
            // The answer is shown on screen, so make sure it never repeats the token.
            let message = failure.error.message.replacingOccurrences(of: token, with: "•••")
            // Meta uses 190 for every token problem, not only for expired ones.
            throw failure.error.code == 190 ? Failure.tokenRejected(message) : .api(message)
        }
        do {
            return try decoder.decode(Response.self, from: data)
        } catch {
            throw Failure.unexpectedResponse
        }
    }
}
