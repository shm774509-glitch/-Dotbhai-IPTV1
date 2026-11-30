import Foundation

enum XtreamError: LocalizedError {
    case invalidServer
    case badResponse
    case unauthorized
    case noChannels

    var errorDescription: String? {
        switch self {
        case .invalidServer: return "تحقق من عنوان السيرفر."
        case .badResponse: return "استجابة غير صالحة من السيرفر."
        case .unauthorized: return "تعذر تسجيل الدخول. تحقق من بيانات Xtream."
        case .noChannels: return "لم يتم العثور على قنوات مباشرة."
        }
    }
}

struct XtreamService {
    func fetchLiveChannels(credentials: XtreamCredentials) async throws -> [IPTVChannel] {
        guard let baseURL = credentials.apiURL else { throw XtreamError.invalidServer }

        var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)
        components?.queryItems?.append(URLQueryItem(name: "action", value: "get_live_streams"))
        guard let url = components?.url else { throw XtreamError.invalidServer }

        var request = URLRequest(url: url)
        request.timeoutInterval = 25
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw XtreamError.badResponse
        }

        do {
            let channels = try JSONDecoder().decode([IPTVChannel].self, from: data)
            guard !channels.isEmpty else { throw XtreamError.noChannels }
            return channels.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        } catch let error as XtreamError {
            throw error
        } catch {
            // Many providers return an object on invalid credentials rather than an array.
            throw XtreamError.unauthorized
        }
    }
}
