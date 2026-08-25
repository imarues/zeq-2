//
//  KiraHomeView.swift
//  KiraStore
//

import SwiftUI
import AltSourceKit
import NukeUI

struct KiraHomeView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var viewModel = MasterStoreViewModel()
    private let recentDays = 7
    private let recentRefreshTimer = Timer.publish(every: 15, on: .main, in: .common).autoconnect()

    private var recentApps: [ASRepository.App] {
        guard let repository = viewModel.homeRecentRepository else { return [] }
        return Self.recentApps(from: repository.apps, days: recentDays)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    KiraHomeNewsCarousel()

                    recentlyAddedSection
                }
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(Color(uiColor: .systemBackground).ignoresSafeArea())
            .navigationTitle("الرئيسية")
            .refreshable {
                await viewModel.loadHomeRecentSources(refresh: true)
            }
        }
        .task {
            await viewModel.loadHomeRecentSources(refresh: true)
        }
        .onReceive(recentRefreshTimer) { _ in
            guard scenePhase == .active else { return }
            Task {
                await viewModel.loadHomeRecentSources(refresh: true)
            }
        }
        .onChange(of: scenePhase) { phase in
            guard phase == .active else { return }
            Task {
                await viewModel.loadHomeRecentSources(refresh: true)
            }
        }
    }

    private var recentlyAddedSection: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center) {
                Text("\(recentApps.count)")
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 34, height: 34)
                    .background(Color(uiColor: .secondarySystemBackground), in: Circle())

                Spacer()

                Text("مضاف مؤخراً")
                    .font(.largeTitle.bold())
                    .multilineTextAlignment(.trailing)
            }
            .padding(.horizontal)

            if viewModel.isLoadingHomeRecent && viewModel.homeRecentRepository == nil {
                VStack(spacing: 10) {
                    ProgressView()
                    Text("جاري جلب أحدث التطبيقات...")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 160)
                .padding(.horizontal)
            } else if recentApps.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "tray")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(.secondary)

                    Text("لا توجد تطبيقات مضافة خلال آخر \(recentDays) أيام")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, minHeight: 160)
                .padding(.horizontal)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(recentApps, id: \.currentUniqueId) { app in
                        KiraRecentAppRow(app: app)

                        Divider()
                            .padding(.leading, 16)
                    }
                }
            }
        }
    }

    private static func recentApps(from apps: [ASRepository.App], days: Int) -> [ASRepository.App] {
        let now = Date()
        let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: now) ?? now.addingTimeInterval(-Double(days) * 24 * 60 * 60)
        let futureTolerance = now.addingTimeInterval(24 * 60 * 60)

        return apps
            .filter { app in
                guard let date = app.currentDate?.date else { return false }
                return date >= cutoff && date <= futureTolerance
            }
            .sorted { lhs, rhs in
                (lhs.currentDate?.date ?? .distantPast) > (rhs.currentDate?.date ?? .distantPast)
            }
    }
}

private struct KiraHomeNewsCarousel: View {
    private let images = [
        "KiraHomeNews1",
        "KiraHomeNews2",
        "KiraHomeNews3",
        "KiraHomeNews4"
    ]
    private let autoSlideTimer = Timer.publish(every: 30, on: .main, in: .common).autoconnect()
    @State private var selectedIndex = 0

    var body: some View {
        TabView(selection: $selectedIndex) {
            ForEach(images.indices, id: \.self) { index in
                Image(images[index])
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .padding(.horizontal)
                    .tag(index)
            }
        }
        .frame(height: 210)
        .tabViewStyle(.page(indexDisplayMode: .automatic))
        .indexViewStyle(.page(backgroundDisplayMode: .interactive))
        .onReceive(autoSlideTimer) { _ in
            guard !images.isEmpty else { return }
            withAnimation(.easeInOut(duration: 0.35)) {
                selectedIndex = (selectedIndex + 1) % images.count
            }
        }
    }
}

private struct KiraRecentAppRow: View {
    let app: ASRepository.App

    var body: some View {
        HStack(spacing: 12) {
            DownloadButtonView(app: app, compact: true)
                .frame(width: 166, alignment: .leading)

            VStack(alignment: .trailing, spacing: 4) {
                Text(app.currentName)
                    .font(.title3.weight(.semibold))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .trailing)

                Text(descriptionText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .trailing)

                if let category = app.category?.trimmingCharacters(in: .whitespacesAndNewlines), !category.isEmpty {
                    Text(category)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }

            KiraRecentAppIcon(iconURL: app.iconURL)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    private var descriptionText: String {
        let values = [
            app.currentVersion,
            app.currentDescription
        ]
        .compactMap { value -> String? in
            guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
                return nil
            }

            return trimmed
        }

        return values.joined(separator: " • ")
    }
}

private struct KiraRecentAppIcon: View {
    let iconURL: URL?

    var body: some View {
        Group {
            if let iconURL {
                LazyImage(url: iconURL) { state in
                    if let image = state.image {
                        image
                            .appIconStyle(size: 66, isCircle: false)
                    } else {
                        placeholderIcon
                    }
                }
            } else {
                placeholderIcon
            }
        }
        .frame(width: 66, height: 66)
    }

    private var placeholderIcon: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(Color(uiColor: .secondarySystemBackground))
            .frame(width: 66, height: 66)
            .overlay {
                Image(systemName: "app.dashed")
                    .font(.title2)
                    .foregroundStyle(.secondary)
            }
    }
}
