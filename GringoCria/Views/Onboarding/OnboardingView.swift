//
//  OnboardingView.swift
//  GringoCria
//
//  Created by João Victor Magno on 21/05/26.
//

import SwiftUI

// MARK: - OnboardingView

struct OnboardingView: View {
    let onComplete: () -> Void

    @State private var currentPage = 0

    private let pages: [OnboardingPage] = [
        OnboardingPage(
            title: "Welcome to GringoCria",
            body: "Learn the Portuguese cariocas actually speak — the real words you'll need at the beach, on the street, and when things get interesting. No textbook phrases.",
            cristoImage: "CristoPose"
        ),
        OnboardingPage(
            title: "Practice before it's real",
            body: "Play out real conversations, train your pronunciation out loud, and check Rio Tips for what locals know. The vendors won't slow down for you — but now you'll know what to say back.",
            cristoImage: "CristoPose2 (1)"
        )
    ]

    var body: some View {
        ZStack {
            // Background
            Image("FundoChatRio")
                .resizable()
                .scaledToFill()
                .ignoresSafeArea()

            Color.black.opacity(0.3)
                .ignoresSafeArea()

            // Content layout
            VStack(spacing: 0) {
                // Text card — upper area
                textCard
                    .padding(.horizontal, 24)
                    .padding(.top, 64)

                Spacer()

                // Cristo — bigger, centered
                Image(pages[currentPage].cristoImage)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 400)
                    .frame(maxWidth: .infinity)
                    .id(currentPage)
                    .transition(.opacity)

                // Page dots below Cristo
                pageDots
                    .padding(.top, 12)
                    .padding(.bottom, 48)
            }

            // Skip — top trailing, dismisses onboarding at any point
            VStack {
                HStack {
                    Spacer()
                    Button("Skip") {
                        onComplete()
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                    .environment(\.colorScheme, .dark)
                    .accessibilityLabel("Skip onboarding")
                }
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            advance()
        }
        .gesture(
            DragGesture(minimumDistance: 20)
                .onEnded { value in
                    let horizontal = value.translation.width
                    let threshold: CGFloat = 50

                    if horizontal < -threshold {
                        advance()
                    } else if horizontal > threshold {
                        goBack()
                    }
                }
        )
        .animation(.easeInOut(duration: 0.35), value: currentPage)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(pages[currentPage].title + ". " + pages[currentPage].body)
        .accessibilityHint(currentPage < pages.count - 1 ? "Double tap or swipe left to advance" : "Double tap or swipe left to get started")
        .accessibilityAddTraits(.isButton)
    }

    // MARK: - Navigation

    private func advance() {
        if currentPage < pages.count - 1 {
            withAnimation(.easeInOut(duration: 0.35)) {
                currentPage += 1
            }
        } else {
            onComplete()
        }
    }

    private func goBack() {
        guard currentPage > 0 else { return }
        withAnimation(.easeInOut(duration: 0.35)) {
            currentPage -= 1
        }
    }

    // MARK: - Subviews

    private var textCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(pages[currentPage].title)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundStyle(.white)

            Text(pages[currentPage].body)
                .font(.body)
                .foregroundStyle(.white.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background {
            RoundedRectangle(cornerRadius: 16)
                .fill(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
        }
        .id(currentPage)
        .transition(.opacity)
    }

    private var pageDots: some View {
        HStack(spacing: 8) {
            ForEach(0..<pages.count, id: \.self) { index in
                Circle()
                    .fill(index == currentPage ? Color.white : Color.white.opacity(0.4))
                    .frame(width: 8, height: 8)
            }
        }
    }
}

// MARK: - Supporting Types

private struct OnboardingPage {
    let title: String
    let body: String
    let cristoImage: String
}

#Preview {
    OnboardingView { }
}
