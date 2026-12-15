//
//  CompletedScenariosView.swift
//  GringoCria
//
//  Lista todos os subcenários (não bloqueados) agrupados por cenário, marcando
//  quais o usuário já concluiu. Acessível tocando em "Scenarios completed" no perfil.
//

import SwiftUI

// MARK: - CompletedScenariosView

struct CompletedScenariosView: View {
    @Environment(ProgressService.self) private var progressService

    @State private var scenarios: [Scenario] = []
    @State private var isLoading = true

    var body: some View {
        Group {
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(scenarios) { scenario in
                        let subs = scenario.subscenarios.filter { !$0.isLocked }
                        if !subs.isEmpty {
                            Section {
                                ForEach(subs) { sub in
                                    row(sub)
                                }
                            } header: {
                                Text(scenario.titleEN)
                                    .foregroundStyle(.white)
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
        }
        .background {
            Image("menu_background")
                .resizable()
                .scaledToFill()
                .ignoresSafeArea()
        }
        .navigationTitle("Scenarios")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            scenarios = await ScenarioRepository.load()
            isLoading = false
        }
    }

    // MARK: - Row

    private func row(_ sub: Subscenario) -> some View {
        let done = progressService.isCompleted(id: sub.id)

        return HStack(spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(done ? .green : .white.opacity(0.35))

            Text(sub.titleEN)
                .foregroundStyle(.white)

            Spacer()

            if done {
                Text("Completed")
                    .font(.caption)
                    .foregroundStyle(.green)
            }
        }
        .listRowBackground(Color.white.opacity(0.08))
    }
}

#Preview {
    NavigationStack {
        CompletedScenariosView()
    }
    .environment(ProgressService())
}
