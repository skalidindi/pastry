import Foundation
import NaturalLanguage

/// Search only local sentence embeddings. The system may not have a model for the query language.
actor SemanticSearch {
    private var vectors: [UUID: (fingerprint: Int, vector: [Double])] = [:]
    private var language: NLLanguage?

    /// Cache only for the lifetime of this strip presentation. Yield recent hits while older items are processed.
    func related(
        to query: String, in clips: [Clip], ignored: Set<String>,
        publish: @MainActor @Sendable ([UUID]) -> Void
    ) async {
        guard !Task.isCancelled, !CapturePolicy.containsSecret(query), !PasswordDetector.looksLikePassword(query) else {
            return
        }
        let detected = NLLanguageRecognizer.dominantLanguage(for: query) ?? .english
        if language != detected {
            vectors.removeAll()
            language = detected
        }
        guard let model = NLEmbedding.sentenceEmbedding(for: detected) ?? NLEmbedding.sentenceEmbedding(for: .english),
            let vector = model.vector(for: query)
        else { return }
        var hits: [(id: UUID, score: Double)] = []
        var previous: [UUID] = []
        for (index, clip) in clips.enumerated() {
            if Task.isCancelled { return }
            if let other = embedding(clip, model: model, ignored: ignored) {
                let score = Self.similarity(vector, other)
                if score >= 0.54 { hits.append((clip.id, score)) }
            }
            if index == 31 || index % 128 == 127 || index == clips.count - 1 {
                let ids = hits.sorted { $0.score > $1.score }.prefix(5).map(\.id)
                if ids != previous {
                    previous = ids
                    await publish(ids)
                }
            }
        }
    }

    private func embedding(_ clip: Clip, model: NLEmbedding, ignored: Set<String>) -> [Double]? {
        guard SmartOrdering.eligible(clip, ignored: ignored) else { return nil }
        let text = String(SmartOrdering.summary(clip).prefix(240))
        guard !text.isEmpty else { return nil }
        let fingerprint = text.hashValue
        if let entry = vectors[clip.id], entry.fingerprint == fingerprint { return entry.vector }
        guard let vector = model.vector(for: text) else { return nil }
        if vectors.count < 2000 { vectors[clip.id] = (fingerprint, vector) }
        return vector
    }

    static func similarity(_ a: [Double], _ b: [Double]) -> Double {
        var dot = 0.0
        var left = 0.0
        var right = 0.0
        for (x, y) in zip(a, b) {
            dot += x * y
            left += x * x
            right += y * y
        }
        return left > 0 && right > 0 ? dot / sqrt(left * right) : 0
    }
}
