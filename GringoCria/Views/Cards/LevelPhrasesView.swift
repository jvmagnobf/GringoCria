//
//  LevelPhrasesView.swift
//  GringoCria
//
//  Lista todas as frases de um nível (galeria por nível). Cada linha mostra a frase
//  em pt-BR, a tradução, as estrelas já conquistadas e um botão para ouvir (TTS).
//  No topo, um atalho para entrar na prática deste nível.
//  Aberta ao tocar num card de nível na tela de Pronunciation Cards.
//

import SwiftUI

// MARK: - LevelPhrasesView

struct LevelPhrasesView: View {
    let level: PronunciationLevel
    let phrases: [PronunciationPhrase]

    @Environment(SpeechService.self) private var tts
    @Environment(ProgressService.self) private var progressService

    @State private var searchText = ""

    var body: some View {
        List {
            // Atalho para a prática deste nível (mesmo fluxo do card de nível)
            Section {
                NavigationLink(value: PracticeDestination(title: level.titleEN, phrases: phrases)) {
                    Label("Practice these phrases", systemImage: "mic.fill")
                        .font(.headline)
                        .foregroundStyle(.green)
                }
                .listRowBackground(Color.white.opacity(0.08))
            }

            // Todas as frases do nível
            Section {
                ForEach(filteredPhrases) { phrase in
                    row(phrase)
                }
            } header: {
                Text("\(phrases.count) phrases")
                    .foregroundStyle(.white)
            }
        }
        .scrollContentBackground(.hidden)
        .background {
            Image("menu_background")
                .resizable()
                .scaledToFill()
                .ignoresSafeArea()
        }
        .navigationTitle(level.titleEN)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "Search phrases")
    }

    // MARK: - Filtering

    private var filteredPhrases: [PronunciationPhrase] {
        guard !searchText.trimmingCharacters(in: .whitespaces).isEmpty else { return phrases }
        let query = searchText.lowercased()
        return phrases.filter {
            $0.phrasePT.lowercased().contains(query) || $0.translationEN.lowercased().contains(query)
        }
    }

    // MARK: - Row

    private func row(_ phrase: PronunciationPhrase) -> some View {
        let stars = progressService.bestStars(for: phrase.id)

        return HStack(spacing: 12) {
            // Botão de ouvir — alvo de toque independente do link de prática
            Button {
                tts.speak(text: phrase.phrasePT, stepId: UUID())
            } label: {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.title3)
                    .foregroundStyle(.green)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Hear \(phrase.phrasePT)")

            // Toque na frase abre a prática já nesta frase
            NavigationLink(
                value: PracticeDestination(
                    title: level.titleEN,
                    phrases: phrases,
                    startPhraseID: phrase.id
                )
            ) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(phrase.phrasePT)
                            .font(.headline)
                            .foregroundStyle(.white)

                        Text(phrase.translationEN)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.6))
                    }

                    Spacer()

                    if stars > 0 {
                        HStack(spacing: 1) {
                            ForEach(0..<stars, id: \.self) { _ in
                                Image(systemName: "star.fill")
                                    .font(.caption2)
                                    .foregroundStyle(.yellow)
                            }
                        }
                    }
                }
            }
            .accessibilityHint("Practice this phrase")
        }
        .listRowBackground(Color.white.opacity(0.08))
    }
}

#Preview {
    NavigationStack {
        LevelPhrasesView(
            level: .easy,
            phrases: [
                PronunciationPhrase(id: "easy-001", phrasePT: "Bom dia", translationEN: "Good morning", difficultyHint: "Nasal 'om'"),
                PronunciationPhrase(id: "easy-002", phrasePT: "Boa noite", translationEN: "Good night", difficultyHint: "Diphthong 'oi'")
            ]
        )
    }
    .environment(SpeechService())
    .environment(ProgressService())
}
