//
//  CardsViewModel.swift
//  GringoCria
//
//  Created by GringoCria on 25/05/26.
//

import Foundation

// MARK: - CardsViewModel

@Observable
@MainActor
final class CardsViewModel {
    private(set) var phrasesByLevel: [PronunciationLevel: [PronunciationPhrase]] = [:]
    private(set) var isLoading: Bool  = false
    private(set) var loadError: String? = nil

    private let progressService: ProgressService

    init(progressService: ProgressService) {
        self.progressService = progressService
    }

    // MARK: - Public

    func load() async {
        guard phrasesByLevel.isEmpty else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            phrasesByLevel = try await PronunciationRepository.load()
        } catch {
            loadError = error.localizedDescription
            print("[CardsViewModel] Erro ao carregar frases: \(error)")
        }
    }

    func phrases(for level: PronunciationLevel) -> [PronunciationPhrase] {
        phrasesByLevel[level] ?? []
    }

    /// Frases já tentadas mas ainda não dominadas (1 ou 2 estrelas), de todos os níveis.
    /// Ordenadas por estrelas crescente — as mais fracas (1★) aparecem primeiro.
    /// Frases nunca tentadas (0★) ficam de fora: são "novas", não "revisão".
    var reviewPhrases: [PronunciationPhrase] {
        PronunciationLevel.allCases
            .flatMap { phrasesByLevel[$0] ?? [] }
            .filter { phrase in
                let stars = progressService.bestStars(for: phrase.id)
                return stars >= 1 && stars < 3
            }
            .sorted { progressService.bestStars(for: $0.id) < progressService.bestStars(for: $1.id) }
    }

    var reviewCount: Int { reviewPhrases.count }

    func totalCount(for level: PronunciationLevel) -> Int {
        phrases(for: level).count
    }

    /// Estrelas conquistadas no nível (soma das melhores notas de cada frase).
    func earnedStars(for level: PronunciationLevel) -> Int {
        progressService.earnedStars(for: level)
    }

    /// Máximo de estrelas possível no nível (3 por frase).
    func totalStars(for level: PronunciationLevel) -> Int {
        totalCount(for: level) * 3
    }

    /// Retorna o progresso de 0.0 a 1.0 medido por estrelas conquistadas.
    func progressPercent(for level: PronunciationLevel) -> Double {
        let total = totalStars(for: level)
        guard total > 0 else { return 0 }
        return Double(earnedStars(for: level)) / Double(total)
    }
}
