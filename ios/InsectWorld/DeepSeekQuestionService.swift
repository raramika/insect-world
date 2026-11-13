import Foundation

struct DeepSeekQuestionService {
    enum ServiceError: Error {
        case invalidResponse
        case entitlementRequired
        case trialExhausted
    }

    /// What lets this request use the paid online AI: an AI Pro transaction, or the free trial.
    enum Credential {
        case subscription(transactionJWS: String)
        case trial(installID: String)

        var isTrial: Bool {
            if case .trial = self { return true }
            return false
        }
    }

    struct Reply {
        let text: String
        /// Present only for free-trial requests: answers left after this one.
        let trialRemaining: Int?
    }

    private struct Request: Encodable {
        let question: String
        let language: String
        let transactionJWS: String?
        let trialID: String?
        let speciesID: String
    }

    private struct Response: Decodable {
        let answer: String
        let model: String
        let trialRemaining: Int?
    }

    private struct ErrorResponse: Decodable {
        let error: String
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
        credential: Credential
    ) async throws -> Reply {
        let payload: Request
        switch credential {
        case .subscription(let transactionJWS):
            payload = Request(question: question, language: language.rawValue,
                              transactionJWS: transactionJWS, trialID: nil, speciesID: species.id)
        case .trial(let installID):
            payload = Request(question: question, language: language.rawValue,
                              transactionJWS: nil, trialID: installID, speciesID: species.id)
        }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 32
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(payload)
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode == 403 {
            // Only the server's explicit answer ends the trial (used up, or switched off).
            // Any other refusal, e.g. a server that predates the trial, just falls back
            // offline for now instead of permanently hiding the trial on this device.
            let code = (try? JSONDecoder().decode(ErrorResponse.self, from: data))?.error
            if credential.isTrial && code == "AI_TRIAL_EXHAUSTED" { throw ServiceError.trialExhausted }
            throw ServiceError.entitlementRequired
        }
        guard let http = response as? HTTPURLResponse, http.statusCode == 200,
              let decoded = try? JSONDecoder().decode(Response.self, from: data),
              decoded.model == "deepseek-v4-flash",
              !decoded.answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ServiceError.invalidResponse
        }
        return Reply(
            text: decoded.answer.trimmingCharacters(in: .whitespacesAndNewlines),
            trialRemaining: decoded.trialRemaining
        )
    }
}
