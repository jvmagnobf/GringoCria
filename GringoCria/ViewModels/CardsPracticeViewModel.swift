//
//  CardsPracticeViewModel.swift
//  GringoCria
//
//  Created by GringoCria on 25/05/26.
//

import Foundation

// MARK: - PracticeFeedback

enum PracticeFeedback: Equatable {
    case idle
    /// O usuário acertou com 1, 2 ou 3 estrelas. O avanço é manual (botão Next).
    case success(stars: Int, transcript: String)
    /// O usuário errou (similaridade < 70%). Não avança.
    case failure(transcript: String)
}

// MARK: - WordResult

/// Resultado por palavra do alvo: a palavra original e se foi reconhecida na fala.
struct WordResult: Identifiable {
    let id = UUID()
    let display: String
    let matched: Bool
}

// MARK: - CardsPracticeViewModel

@Observable
@MainActor
final class CardsPracticeViewModel {
    // MARK: - Public State

    private(set) var currentIndex: Int          = 0
    private(set) var feedback: PracticeFeedback = .idle
    private(set) var showTranslation: Bool      = false

    // MARK: - Private

    private let phrases:         [PronunciationPhrase]
    private let progressService: ProgressService
    private let speechService:   SpeechRecognitionService

    init(
        phrases: [PronunciationPhrase],
        progressService: ProgressService,
        speechService: SpeechRecognitionService,
        startPhraseID: String? = nil
    ) {
        self.phrases         = phrases
        self.progressService = progressService
        self.speechService   = speechService

        // Se a galeria pediu uma frase específica (toque numa frase), abre direto nela.
        // Caso contrário, começa na primeira ainda não perfeita (< 3 estrelas), para
        // incentivar melhorar o que falta. Se todas já têm 3 estrelas, começa do início.
        if let startPhraseID, let index = phrases.firstIndex(where: { $0.id == startPhraseID }) {
            self.currentIndex = index
        } else {
            self.currentIndex = firstImperfectIndex()
        }
    }

    // MARK: - Computed

    var currentPhrase: PronunciationPhrase? {
        guard phrases.indices.contains(currentIndex) else { return nil }
        return phrases[currentIndex]
    }

    var total: Int { phrases.count }

    /// Estrelas conquistadas neste deck (soma das melhores notas de cada frase).
    /// Funciona para qualquer conjunto de frases — um nível ou o deck de revisão.
    var earnedStars: Int {
        phrases.reduce(0) { $0 + progressService.bestStars(for: $1.id) }
    }

    /// Máximo de estrelas possível no nível (3 por frase).
    var totalStars: Int {
        total * 3
    }

    /// Progresso medido por estrelas conquistadas / total possível.
    var progressPercent: Double {
        guard totalStars > 0 else { return 0 }
        return Double(earnedStars) / Double(totalStars)
    }

    var isRecording: Bool {
        speechService.isRecording
    }

    /// Posição da frase atual (1-based) para exibição "3 / 50".
    var currentPosition: Int { currentIndex + 1 }

    var canGoPrevious: Bool { currentIndex > 0 }
    var canGoNext: Bool { currentIndex < phrases.count - 1 }

    /// Melhor pontuação histórica (1-3) para a frase atual. 0 se nunca completou.
    var currentPhraseBestStars: Int {
        guard let phrase = currentPhrase else { return 0 }
        return progressService.bestStars(for: phrase.id)
    }

    /// Compara cada palavra do alvo com a transcrição. Uma palavra conta como
    /// reconhecida ("matched") se sua forma normalizada aparece na fala.
    /// Usado para mostrar visualmente quais palavras o usuário acertou/errou.
    func wordBreakdown(forTranscript transcript: String) -> [WordResult] {
        guard let target = currentPhrase?.phrasePT else { return [] }

        let spokenWords = Set(
            normalize(transcript)
                .split(separator: " ")
                .map(String.init)
        )

        return target
            .split(separator: " ")
            .map(String.init)
            .map { word in
                let normalizedWord = normalize(word)
                // Tokens que viram vazio após normalizar (ex.: pontuação solta) não penalizam.
                let matched = normalizedWord.isEmpty || spokenWords.contains(normalizedWord)
                return WordResult(display: word, matched: matched)
            }
    }

    // MARK: - Public Actions

    func toggleTranslation() {
        showTranslation.toggle()
    }

    func startListening() {
        Task {
            guard await speechService.requestPermissions() else { return }
            try? await speechService.startRecording()
        }
    }

    func stopListening() {
        Task {
            guard let transcript = await speechService.stopRecording(),
                  let phrase     = currentPhrase
            else {
                feedback = .idle
                return
            }

            let stars = scoreMatch(transcript: transcript, target: phrase.phrasePT)

            if stars >= 1 {
                feedback = .success(stars: stars, transcript: transcript)
                progressService.markPhraseCompleted(id: phrase.id, stars: stars)
                // Sem avanço automático — o usuário decide quando ir para a próxima
                // (botão Next) ou tentar de novo para melhorar a nota.
            } else {
                feedback = .failure(transcript: transcript)
            }
        }
    }

    func resetFeedback() {
        feedback = .idle
        showTranslation = false
    }

    /// Avança para a próxima frase manualmente. Não pula frases já completadas —
    /// o usuário pode revisitar qualquer card para melhorar a nota.
    func goToNext() {
        guard canGoNext else { return }
        currentIndex += 1
        feedback = .idle
        showTranslation = false
    }

    /// Volta para a frase anterior (permite refazer cards com menos de 3 estrelas).
    func goToPrevious() {
        guard canGoPrevious else { return }
        currentIndex -= 1
        feedback = .idle
        showTranslation = false
    }

    // MARK: - Private — Scoring

    /// Normaliza: lowercase + sem pontuação + trim. Preserva acentos/nasais.
    private func normalize(_ s: String) -> String {
        s.lowercased()
         .components(separatedBy: .punctuationCharacters).joined()
         .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Retorna 0 (falhou), 1, 2 ou 3 estrelas baseado na similaridade.
    /// 3★ = match exato, 2★ ≥ 85% similaridade, 1★ ≥ 70%.
    private func scoreMatch(transcript: String, target: String) -> Int {
        let normalizedTranscript = normalize(transcript)
        let normalizedTarget     = normalize(target)

        guard !normalizedTranscript.isEmpty, !normalizedTarget.isEmpty else { return 0 }

        if normalizedTranscript == normalizedTarget { return 3 }

        let similarity = similarityRatio(normalizedTranscript, normalizedTarget)

        switch similarity {
        case 0.85...: return 2
        case 0.70...: return 1
        default:      return 0
        }
    }

    /// Similaridade entre 0.0 e 1.0 usando distância de Levenshtein normalizada.
    private func similarityRatio(_ a: String, _ b: String) -> Double {
        let maxLen = max(a.count, b.count)
        guard maxLen > 0 else { return 1.0 }
        let distance = levenshteinDistance(a, b)
        return 1.0 - (Double(distance) / Double(maxLen))
    }

    /// Distância de Levenshtein — edições mínimas (insert/delete/substitute) para a → b.
    private func levenshteinDistance(_ a: String, _ b: String) -> Int {
        let aChars = Array(a)
        let bChars = Array(b)
        let m = aChars.count
        let n = bChars.count

        if m == 0 { return n }
        if n == 0 { return m }

        var previous = Array(0...n)
        var current  = Array(repeating: 0, count: n + 1)

        for i in 1...m {
            current[0] = i
            for j in 1...n {
                let cost = aChars[i - 1] == bChars[j - 1] ? 0 : 1
                current[j] = min(
                    previous[j] + 1,        // deletion
                    current[j - 1] + 1,     // insertion
                    previous[j - 1] + cost  // substitution
                )
            }
            swap(&previous, &current)
        }

        return previous[n]
    }

    // MARK: - Private — Navigation

    /// Primeira frase com menos de 3 estrelas. Se todas já estão perfeitas, retorna 0.
    private func firstImperfectIndex() -> Int {
        phrases.indices.first {
            progressService.bestStars(for: phrases[$0].id) < 3
        } ?? 0
    }
}
