import Foundation

struct XtreamCredentials {
    var server: String
    var username: String
    var password: String

    var normalizedServer: String {
        var value = server.trimmingCharacters(in: .whitespacesAndNewlines)
        while value.hasSuffix("/") { value.removeLast() }
        if !value.hasPrefix("http://") && !value.hasPrefix("https://") {
            value = "https://" + value
        }
        return value
    }

    var apiURL: URL? {
        var components = URLComponents(string: normalizedServer + "/player_api.php")
        components?.queryItems = [
            URLQueryItem(name: "username", value: username),
            URLQueryItem(name: "password", value: password)
        ]
        return components?.url
    }

    func liveURL(for channel: IPTVChannel) -> URL? {
        // Xtream-compatible live URL. The provider may require .m3u8 instead of .ts.
        URL(string: "\(normalizedServer)/live/\(username)/\(password)/\(channel.streamID).m3u8")
    }
}

struct IPTVChannel: Identifiable, Decodable, Hashable {
    let streamID: Int
    let name: String
    let streamIcon: String?

    var id: Int { streamID }

    enum CodingKeys: String, CodingKey {
        case streamID = "stream_id"
        case name
        case streamIcon = "stream_icon"
    }
}
