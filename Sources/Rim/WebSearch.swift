import Foundation
import RimCore

/// Finds web pages for free.
enum WebSearch {
    /// Both services work without an account, up to a limit for each person. The second one is for when the first is
    /// used up or finds nothing; its free limit is only a few searches a day.
    /// - Parameter shortcuts: how many shortcuts the pages must list to be worth reading.
    static func pages(_ query: String, shortcuts: Int = 6) async throws -> [WebNotes.Page] {
        var failure: Error = PadResearch.Failure.nothingFound
        var hasAnswer = false
        for search in [exa, firecrawl] {
            do {
                let pages = try await search(query)
                if ShortcutList.read(pages).count >= shortcuts { return pages }
                hasAnswer = true
            } catch {
                try Task.checkCancellation()
                // "Used up for today" tells the user more than the other service's error.
                if case PadResearch.Failure.searchLimit = failure { continue }
                failure = error
            }
        }
        throw hasAnswer ? PadResearch.Failure.nothingFound : failure
    }

    /// docs.exa.ai/reference/exa-mcp
    private static func exa(_ query: String) async throws -> [WebNotes.Page] {
        struct Reply: Decodable {
            struct Result: Decodable { var content: [Content]; var isError: Bool? }
            struct Content: Decodable { var text: String? }
            var result: Result?
        }
        let data = try await post("https://mcp.exa.ai/mcp", [
            "jsonrpc": "2.0", "id": 1, "method": "tools/call",
            "params": ["name": "web_search_exa", "arguments": ["query": query, "numResults": 5] as [String: Any]] as [String: Any],
        ])
        // The answer comes as an event stream: the JSON follows "data: ".
        let lines = String(decoding: data, as: UTF8.self).split(separator: "\n")
        let json = lines.first { $0.hasPrefix("data: ") }.map { $0.dropFirst(6) } ?? lines.joined()[...]
        guard let result = try JSONDecoder().decode(Reply.self, from: Data(json.utf8)).result else { throw PadResearch.Failure.noAnswer }
        if result.isError == true {
            let isLimit = result.content.contains { $0.text?.lowercased().contains("limit") == true }
            throw isLimit ? PadResearch.Failure.searchLimit : .noAnswer
        }
        return WebNotes.pages(fromList: result.content.compactMap(\.text).joined(separator: "\n"))
    }

    /// docs.firecrawl.dev/rate-limits
    private static func firecrawl(_ query: String) async throws -> [WebNotes.Page] {
        struct Reply: Decodable {
            struct Results: Decodable { var web: [Page]? }
            struct Page: Decodable { var title: String?; var markdown: String? }
            var data: Results?
        }
        let data = try await post("https://api.firecrawl.dev/v2/search", [
            "query": query, "limit": 3, "scrapeOptions": ["formats": ["markdown"], "onlyMainContent": true] as [String: Any],
        ])
        return try JSONDecoder().decode(Reply.self, from: data).data?.web?.map { .init(title: $0.title ?? "", markdown: $0.markdown ?? "") } ?? []
    }

    private static func post(_ address: String, _ body: [String: Any]) async throws -> Data {
        var request = URLRequest(url: URL(string: address)!, timeoutInterval: 60)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json, text/event-stream", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession(configuration: .ephemeral).data(for: request)
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: return data
        case 402, 429: throw PadResearch.Failure.searchLimit
        default: throw PadResearch.Failure.noAnswer
        }
    }
}
