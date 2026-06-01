//
//  ProfileViewModel.swift
//  GringoCria
//
//  Created by João Victor Magno on 12/05/26.
//

import Foundation
import UIKit

// MARK: - LevelStarStat

/// Estatística de estrelas de um nível de pronúncia, para o "quarto de troféus".
struct LevelStarStat: Identifiable {
    let level: PronunciationLevel
    let earned: Int
    let total: Int

    var id: PronunciationLevel { level }
    var progress: Double { total > 0 ? Double(earned) / Double(total) : 0 }
}

// MARK: - ProfileViewModel

@Observable
@MainActor
final class ProfileViewModel {
    private(set) var profileImage: UIImage?
    var nickname: String
    private(set) var nicknameError: String?
    private(set) var hasChanges = false
    private(set) var isSaving: Bool = false
    private(set) var statusMessage: String?
    private(set) var totalScenarios: Int = 0
    private(set) var pronunciationStats: [LevelStarStat] = []

    private let profileService: ProfileService
    private let progressService: ProgressService
    private var savedNickname: String
    private var savedProfileImage: UIImage?
    private var hasProfilePhotoChanges = false
    private var hasLoadedProfilePhoto = false

    var completedCount: Int { progressService.completedIDs.count }

    /// Total de estrelas conquistadas em todos os níveis de pronúncia.
    var totalStarsEarned: Int { pronunciationStats.reduce(0) { $0 + $1.earned } }

    /// Total de estrelas possíveis (3 por frase) em todos os níveis.
    var totalStarsPossible: Int { pronunciationStats.reduce(0) { $0 + $1.total } }

    init(
        profileService: ProfileService? = nil,
        progressService: ProgressService
    ) {
        // ProfileService é instanciado dentro do init @MainActor para evitar avaliação
        // de default em contexto nonisolated (Swift 6.2 strict concurrency).
        let service = profileService ?? ProfileService()
        let loadedNickname = service.loadNickname()

        self.profileService = service
        self.progressService = progressService
        self.savedNickname = loadedNickname
        self.nickname = loadedNickname
    }

    // MARK: - Public

    func loadProfilePhoto() async {
        guard !hasLoadedProfilePhoto else { return }
        hasLoadedProfilePhoto = true

        let loadedProfileImage = await profileService.loadProfilePhoto()
        profileImage = loadedProfileImage
        savedProfileImage = loadedProfileImage
        updateChangeState()
    }

    func validateNickname() {
        let result = profileService.validateAndLimit(nickname)
        nickname = result.validated
        nicknameError = result.error
        statusMessage = nil
        updateChangeState()
    }

    func updateProfilePhoto(_ image: UIImage) {
        profileImage = image
        hasProfilePhotoChanges = true
        statusMessage = nil
        updateChangeState()
    }

    func saveChanges() async {
        isSaving = true
        defer { isSaving = false }

        validateNickname()
        guard nicknameError == nil else { return }

        let finalNickname = profileService.saveNickname(nickname)

        if hasProfilePhotoChanges, let profileImage {
            await profileService.saveProfilePhoto(profileImage)
        }

        nickname = finalNickname
        savedNickname = finalNickname
        savedProfileImage = profileImage
        hasProfilePhotoChanges = false
        hasChanges = false
        statusMessage = "Profile updated"
    }

    func loadTotalScenarios() async {
        let scenarios = await ScenarioRepository.load()
        totalScenarios = scenarios
            .flatMap { $0.subscenarios }
            .filter { !$0.isLocked }
            .count
    }

    /// Carrega as estatísticas de estrelas por nível combinando a contagem de frases
    /// (PronunciationRepository) com as estrelas conquistadas (ProgressService).
    func loadPronunciationStats() async {
        guard let phrasesByLevel = try? await PronunciationRepository.load() else { return }

        pronunciationStats = PronunciationLevel.allCases.map { level in
            let count = phrasesByLevel[level]?.count ?? 0
            return LevelStarStat(
                level: level,
                earned: progressService.earnedStars(for: level),
                total: count * 3
            )
        }
    }

    func cancelChanges() {
        nickname = savedNickname
        profileImage = savedProfileImage
        nicknameError = nil
        statusMessage = nil
        hasProfilePhotoChanges = false
        hasChanges = false
    }

    // MARK: - Private

    private func updateChangeState() {
        hasChanges = nickname != savedNickname || hasProfilePhotoChanges
    }
}
