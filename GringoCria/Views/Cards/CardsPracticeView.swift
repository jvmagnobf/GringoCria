//
//  CardsPracticeView.swift
//  GringoCria
//
//  Created by GringoCria on 25/05/26.
//

import SwiftUI

// MARK: - CardsPracticeView

struct CardsPracticeView: View {
    let title:           String
    let phrases:         [PronunciationPhrase]
    let progressService: ProgressService
    let speechService:   SpeechRecognitionService

    @Environment(SpeechService.self) private var ttsService

    @State private var viewModel: CardsPracticeViewModel?

    var body: some View {
        ZStack {
            backgroundGradient

            if let viewModel {
                VStack(spacing: 0) {
                    progressHeader(viewModel: viewModel)
                        .padding(.horizontal, 20)
                        .padding(.top, 16)
                        .padding(.bottom, 24)

                    phraseCard(viewModel: viewModel)
                        .padding(.horizontal, 20)

                    Spacer()

                    feedbackArea(viewModel: viewModel)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 20)

                    bottomControls(viewModel: viewModel)
                        .padding(.horizontal, 32)
                        .padding(.bottom, 40)
                        .safeAreaPadding(.bottom)
                }
                // Haptic conforme o resultado: 3★ sucesso, 2★ médio, 1★ leve, erro = .error
                .sensoryFeedback(trigger: viewModel.feedback) { _, newValue in
                    switch newValue {
                    case .idle:
                        return nil
                    case .failure:
                        return .error
                    case .success(let stars, _):
                        switch stars {
                        case 3:  return .success
                        case 2:  return .impact(weight: .medium)
                        default: return .impact(weight: .light)
                        }
                    }
                }
                // Toque leve ao iniciar a gravação
                .sensoryFeedback(trigger: viewModel.isRecording) { _, isRecording in
                    isRecording ? .impact(weight: .light) : nil
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if viewModel == nil {
                viewModel = CardsPracticeViewModel(
                    phrases: phrases,
                    progressService: progressService,
                    speechService: speechService
                )
            }
        }
    }

    // MARK: - Progress Header

    private func progressHeader(viewModel: CardsPracticeViewModel) -> some View {
        VStack(spacing: 8) {
            HStack {
                // Posição atual no nível
                Text("Phrase \(viewModel.currentPosition) / \(viewModel.total)")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.8))

                Spacer()

                // Progresso por estrelas conquistadas
                HStack(spacing: 4) {
                    Image(systemName: "star.fill")
                        .font(.caption)
                        .foregroundStyle(.yellow)
                    Text("\(viewModel.earnedStars) / \(viewModel.totalStars)")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(.white.opacity(0.9))
                }
            }

            ProgressView(value: viewModel.progressPercent)
                .tint(.yellow)
        }
    }

    // MARK: - Phrase Card

    @ViewBuilder
    private func phraseCard(viewModel: CardsPracticeViewModel) -> some View {
        if let phrase = viewModel.currentPhrase {
            VStack(spacing: 16) {
                // Best score histórico (canto superior direito)
                HStack {
                    Spacer()
                    if viewModel.currentPhraseBestStars > 0 {
                        starsRow(filled: viewModel.currentPhraseBestStars, size: 12, spacing: 2, dimmed: true)
                            .transition(.opacity)
                    }
                }

                Text(phrase.phrasePT)
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.6)

                // Dica fonética (campo difficultyHint já autorado em todas as frases)
                if !phrase.difficultyHint.isEmpty {
                    HStack(spacing: 5) {
                        Image(systemName: "lightbulb.fill")
                            .font(.caption2)
                            .foregroundStyle(.yellow.opacity(0.85))
                        Text(phrase.difficultyHint)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(.white.opacity(0.08), in: Capsule())
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Pronunciation tip: \(phrase.difficultyHint)")
                }

                if viewModel.showTranslation {
                    Text(phrase.translationEN)
                        .font(.title3)
                        .foregroundStyle(.white.opacity(0.75))
                        .multilineTextAlignment(.center)
                        .transition(.opacity.combined(with: .scale(scale: 0.95)))
                }

                HStack(spacing: 24) {
                    // Ouvir a frase em pt-BR
                    Button {
                        ttsService.speak(text: phrase.phrasePT, stepId: UUID())
                    } label: {
                        Image(systemName: ttsService.isSpeaking ? "speaker.wave.3.fill" : "speaker.wave.2")
                            .font(.title2)
                            .foregroundStyle(ttsService.isSpeaking ? .green : .white.opacity(0.7))
                    }
                    .accessibilityLabel("Hear the phrase")

                    // Alternar tradução
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            viewModel.toggleTranslation()
                        }
                    } label: {
                        Image(systemName: viewModel.showTranslation ? "globe.badge.chevron.backward" : "globe")
                            .font(.title2)
                            .foregroundStyle(.white.opacity(0.7))
                    }
                    .accessibilityLabel(viewModel.showTranslation ? "Hide translation" : "Show translation")
                }
            }
            .padding(32)
            .frame(maxWidth: .infinity)
            .glassEffect(in: RoundedRectangle(cornerRadius: 20))
        }
    }

    // MARK: - Feedback Area

    @ViewBuilder
    private func feedbackArea(viewModel: CardsPracticeViewModel) -> some View {
        Group {
            switch viewModel.feedback {
            case .idle:
                Text("Hold the button and speak the phrase")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.6))
                    .multilineTextAlignment(.center)

            case .success(let stars, let transcript):
                successView(viewModel: viewModel, stars: stars, transcript: transcript)
                    .id(transcript)
                    .transition(.scale.combined(with: .opacity))

            case .failure(let transcript):
                failureView(viewModel: viewModel, transcript: transcript)
                    .id(transcript)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .frame(minHeight: 120)
        .animation(.easeInOut(duration: 0.25), value: viewModel.feedback)
    }

    /// UI de sucesso com estrelas animadas + breakdown por palavra quando < 3★.
    private func successView(viewModel: CardsPracticeViewModel, stars: Int, transcript: String) -> some View {
        VStack(spacing: 8) {
            CelebrationStars(stars: stars)

            Text(successTitle(for: stars))
                .font(.headline)
                .foregroundStyle(stars == 3 ? .green : .yellow)

            if stars < 3 {
                VStack(spacing: 4) {
                    highlightedTarget(viewModel.wordBreakdown(forTranscript: transcript))
                        .font(.callout)
                        .multilineTextAlignment(.center)
                    Text("Hold the mic to try for 3 stars")
                        .font(.caption2)
                        .foregroundStyle(.yellow.opacity(0.8))
                }
            }
        }
    }

    /// UI de erro com breakdown por palavra (verde = reconhecida, vermelho = errou).
    private func failureView(viewModel: CardsPracticeViewModel, transcript: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 34))
                .foregroundStyle(.red)

            highlightedTarget(viewModel.wordBreakdown(forTranscript: transcript))
                .font(.title3)
                .multilineTextAlignment(.center)

            Text("Green = nailed it · Red = try again")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.5))
        }
    }

    private func successTitle(for stars: Int) -> String {
        switch stars {
        case 3:  return "Perfect!"
        case 2:  return "Almost there!"
        default: return "Getting closer!"
        }
    }

    /// Monta a frase-alvo colorindo cada palavra: verde = reconhecida, vermelho = errou.
    private func highlightedTarget(_ results: [WordResult]) -> Text {
        var attr = AttributedString()
        for (index, result) in results.enumerated() {
            var piece = AttributedString(result.display)
            piece.foregroundColor = result.matched ? .green : .red
            piece.inlinePresentationIntent = .stronglyEmphasized
            attr.append(piece)
            if index < results.count - 1 {
                attr.append(AttributedString(" "))
            }
        }
        return Text(attr)
    }

    // MARK: - Stars

    /// Linha de até 3 estrelas. `filled` define quantas estão preenchidas.
    private func starsRow(filled: Int, size: CGFloat, spacing: CGFloat, dimmed: Bool = false) -> some View {
        HStack(spacing: spacing) {
            ForEach(0..<3) { index in
                Image(systemName: index < filled ? "star.fill" : "star")
                    .font(.system(size: size, weight: .semibold))
                    .foregroundStyle(
                        index < filled
                            ? (dimmed ? Color.yellow.opacity(0.65) : Color.yellow)
                            : .white.opacity(0.25)
                    )
            }
        }
    }

    // MARK: - Bottom Controls

    private func bottomControls(viewModel: CardsPracticeViewModel) -> some View {
        let hasSuccess: Bool = {
            if case .success = viewModel.feedback { return true }
            return false
        }()

        return HStack(spacing: 0) {
            navButton(
                systemName: "chevron.left",
                enabled: viewModel.canGoPrevious,
                highlighted: false
            ) {
                withAnimation(.easeInOut(duration: 0.2)) { viewModel.goToPrevious() }
            }
            .accessibilityLabel("Previous phrase")

            Spacer()

            micButton(viewModel: viewModel)

            Spacer()

            navButton(
                systemName: "chevron.right",
                enabled: viewModel.canGoNext,
                highlighted: hasSuccess && viewModel.canGoNext
            ) {
                withAnimation(.easeInOut(duration: 0.2)) { viewModel.goToNext() }
            }
            .accessibilityLabel("Next phrase")
        }
    }

    /// Botão circular de navegação (anterior/próxima). Quando `highlighted`,
    /// ganha destaque verde para sinalizar que o usuário pode avançar.
    private func navButton(
        systemName: String,
        enabled: Bool,
        highlighted: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(
                    highlighted ? .white : .white.opacity(enabled ? 0.9 : 0.25)
                )
                .frame(width: 56, height: 56)
                .background {
                    if highlighted {
                        Circle().fill(Color.green)
                    }
                }
                .glassEffect(in: Circle())
                .scaleEffect(highlighted ? 1.08 : 1.0)
                .animation(.easeInOut(duration: 0.2), value: highlighted)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    // MARK: - Mic Button (push-to-talk)

    private func micButton(viewModel: CardsPracticeViewModel) -> some View {
        let isRecording = viewModel.isRecording

        return Circle()
            .fill(isRecording ? Color.red.opacity(0.85) : Color.white.opacity(0.15))
            .frame(width: 80, height: 80)
            .overlay {
                Image(systemName: isRecording ? "mic.fill" : "mic")
                    .font(.system(size: 32))
                    .foregroundStyle(.white)
            }
            .glassEffect(in: Circle())
            .scaleEffect(isRecording ? 1.15 : 1.0)
            .animation(.easeInOut(duration: 0.15), value: isRecording)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !isRecording else { return }
                        viewModel.resetFeedback()
                        viewModel.startListening()
                    }
                    .onEnded { _ in
                        viewModel.stopListening()
                    }
            )
            .accessibilityLabel(isRecording ? "Recording — release to check" : "Hold to record")
    }

    // MARK: - Background

    private var backgroundGradient: some View {
        Image("FundoChatRio")
            .resizable()
            .scaledToFill()
            .ignoresSafeArea()
    }
}

// MARK: - CelebrationStars

/// Estrelas que surgem em sequência com um "pop" elástico ao aparecer.
/// 3★ ganha um brilho mais forte para reforçar a recompensa.
private struct CelebrationStars: View {
    let stars: Int

    @State private var appeared = false

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<3) { index in
                Image(systemName: index < stars ? "star.fill" : "star")
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(index < stars ? .yellow : .white.opacity(0.25))
                    .scaleEffect(appeared ? 1 : 0.2)
                    .opacity(appeared ? 1 : 0)
                    .animation(
                        .spring(response: 0.42, dampingFraction: 0.5)
                            .delay(Double(index) * 0.12),
                        value: appeared
                    )
            }
        }
        .shadow(color: .yellow.opacity(stars == 3 ? 0.85 : 0.35), radius: stars == 3 ? 16 : 8)
        .onAppear { appeared = true }
    }
}

#Preview {
    NavigationStack {
        CardsPracticeView(
            title: "Easy",
            phrases: [
                PronunciationPhrase(
                    id: "easy-001",
                    phrasePT: "Bom dia",
                    translationEN: "Good morning",
                    difficultyHint: "Nasal 'om'"
                ),
                PronunciationPhrase(
                    id: "easy-002",
                    phrasePT: "Boa noite",
                    translationEN: "Good night",
                    difficultyHint: "Diphthong 'oi'"
                )
            ],
            progressService: ProgressService(),
            speechService: SpeechRecognitionService()
        )
    }
    .environment(SpeechService())
}
