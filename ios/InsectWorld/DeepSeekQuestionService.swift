import Foundation

struct DeepSeekQuestionService {
    enum ServiceError: Error {
        case invalidResponse
        case entitlementRequired
    }

    private struct Request: Encodable {
        let question: String
        let language: String
        let transactionJWS: String
        let speciesID: String
    }

    private struct Response: Decodable {
        let answer: String
        let model: String
    }

    private let session: URLSession
    private let endpoint: URL

    init(
        session: URLSession = .shared,
        endpoint: URL = URL(string: "https://insect-world.xinghebit.com/api/ai/ask")!
    ) {
        self.session = session
        self.endpoint = endpoint
    }

    func answer(
        question: String,
        species: MetalInsectCatalog.Species,
        language: MetalInsectCatalog.Language,
        transactionJWS: String
    ) async throws -> String {
        let payload = Request(
            question: question,
            language: language.rawValue,
            transactionJWS: transactionJWS,
            speciesID: species.id
        )
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 32
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(payload)
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode == 403 {
            throw ServiceError.entitlementRequired
        }
        guard let http = response as? HTTPURLResponse, http.statusCode == 200,
              let decoded = try? JSONDecoder().decode(Response.self, from: data),
              decoded.model == "deepseek-v4-flash",
              !decoded.answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ServiceError.invalidResponse
        }
        return decoded.answer.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
