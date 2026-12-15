//
//  SpeechService.swift
//  GringoCria
//
//  Created by João Victor Magno on 11/05/26.
//

import AVFoundation

// MARK: - SpeechService
//
// @MainActor garante que todas as propriedades @Observable sejam acessadas
// apenas na main thread, eliminando o data race que o Swift 6 detecta na
// conformidade com AVSpeechSynthesizerDelegate (cujos callbacks chegam de
// threads arbitrárias do AVFoundation).
// Os métodos do delegate são marcados como nonisolated e despacham de volta
// para o MainActor via Task { @MainActor in … }.

@Observable
@MainActor
final class SpeechService: NSObject {
    private let synthesizer = AVSpeechSynthesizer()
    private(set) var isSpeaking: Bool             = false
    /// True enquanto a fala atual foi pedida em velocidade lenta (botão tartaruga).
    private(set) var isSpeakingSlow: Bool         = false
    private(set) var currentSpeakingStepId: UUID? = nil

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    // MARK: - Public

    /// Fala o texto em pt-BR. Com `slow: true`, usa velocidade reduzida para o
    /// aprendiz destrinchar sílaba por sílaba (botão tartaruga).
    func speak(text: String, stepId: UUID, slow: Bool = false) {
        // Para fala anterior se houver
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        // Garante a sessão em modo de reprodução. Sem isto, o TTS fica mudo nos Cards:
        // o SpeechRecognitionService deixa a sessão em `.record` (e desativada) após
        // gravar, categoria que não permite playback. `.playback` também faz o áudio
        // tocar mesmo com o telefone no silencioso — desejável para ouvir a frase.
        configureAudioSessionForPlayback()

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = bestPortugueseBRVoice()
        // Normal: ligeiramente abaixo do default (0.5) para facilitar o aprendizado.
        // Lenta: bem reduzida, sem soar robótica demais.
        utterance.rate = slow ? 0.30 : 0.47

        currentSpeakingStepId = stepId
        isSpeakingSlow = slow
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    // MARK: - Private

    private func configureAudioSessionForPlayback() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [])
        try? session.setActive(true, options: [])
    }

    /// Retorna a melhor voz pt-BR disponível no dispositivo:
    /// Premium > Enhanced > Default. Vozes de qualidade superior
    /// podem ser baixadas em Ajustes > Acessibilidade > Conteúdo Falado > Vozes.
    private func bestPortugueseBRVoice() -> AVSpeechSynthesisVoice? {
        let best = AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language == "pt-BR" }
            .sorted { $0.quality.rawValue > $1.quality.rawValue }
            .first
        return best ?? AVSpeechSynthesisVoice(language: "pt-BR")
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        isSpeaking = false
        isSpeakingSlow = false
        currentSpeakingStepId = nil
    }
}

// MARK: - AVSpeechSynthesizerDelegate

extension SpeechService: AVSpeechSynthesizerDelegate {
    // nonisolated: o protocolo não exige isolamento de ator.
    // Despachamos de volta ao MainActor para atualizar as propriedades @Observable
    // sem data race — compatível com Swift 6 strict concurrency.
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            self?.isSpeaking = true
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            self?.isSpeaking = false
            self?.isSpeakingSlow = false
            self?.currentSpeakingStepId = nil
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            self?.isSpeaking = false
            self?.isSpeakingSlow = false
            self?.currentSpeakingStepId = nil
        }
    }
}
