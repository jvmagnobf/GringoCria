//
//  TipsView.swift
//  GringoCria
//
//  Created by João Victor Magno on 20/05/26.
//

import SwiftUI

// MARK: - TipsView

struct TipsView: View {
    @State private var viewModel = TipsViewModel()
    @State private var searchText = ""

    private let emergencyID = "emergency"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Things nobody tells you until it's too late.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.65))
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 24)

                if let error = viewModel.loadError {
                    Text(error)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 16)
                } else {
                    LazyVStack(spacing: 12) {
                        // Emergency fixo no topo (começa expandido, com destaque)
                        if let emergency = emergencyTip, matches(emergency) {
                            TipCard(tip: emergency, startsExpanded: true, highlighted: true)
                        }

                        ForEach(filteredOtherTips) { tip in
                            TipCard(tip: tip)
                        }

                        if hasNoResults {
                            Text("No tips match \"\(searchText)\".")
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.6))
                                .frame(maxWidth: .infinity)
                                .padding(.top, 24)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
        }
        .background {
            Image("menu_background")
                .resizable()
                .scaledToFill()
                .ignoresSafeArea()
        }
        .navigationTitle("Rio Tips")
        .navigationBarTitleDisplayMode(.large)
        .searchable(text: $searchText, prompt: "Search tips")
        .task { await viewModel.load() }
    }

    // MARK: - Filtering

    private var emergencyTip: Tip? {
        viewModel.tips.first { $0.id == emergencyID }
    }

    private var otherTips: [Tip] {
        viewModel.tips.filter { $0.id != emergencyID }
    }

    private var filteredOtherTips: [Tip] {
        otherTips.filter(matches)
    }

    /// Um tip casa com a busca se o termo aparece no título ou no corpo.
    private func matches(_ tip: Tip) -> Bool {
        guard !searchText.trimmingCharacters(in: .whitespaces).isEmpty else { return true }
        let query = searchText.lowercased()
        return tip.title.lowercased().contains(query) || tip.body.lowercased().contains(query)
    }

    private var hasNoResults: Bool {
        guard !searchText.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        let emergencyMatches = emergencyTip.map(matches) ?? false
        return filteredOtherTips.isEmpty && !emergencyMatches
    }
}

// MARK: - TipCard

private struct TipCard: View {
    let tip: Tip
    let highlighted: Bool

    @State private var isExpanded: Bool

    init(tip: Tip, startsExpanded: Bool = false, highlighted: Bool = false) {
        self.tip = tip
        self.highlighted = highlighted
        _isExpanded = State(initialValue: startsExpanded)
    }

    var body: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.22)) {
                isExpanded.toggle()
            }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Text(tip.emoji)
                        .font(.title2)

                    Text(tip.title)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.leading)

                    Spacer()

                    Image(systemName: "chevron.down")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(.white.opacity(0.6))
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }

                if isExpanded {
                    Text(tip.body)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .glassEffect(in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                if highlighted {
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(.red.opacity(0.5), lineWidth: 1)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint(isExpanded ? "Tap to collapse" : "Tap to expand")
    }
}

#Preview {
    NavigationStack {
        TipsView()
    }
}
