//
//  AppstoreView.swift
//  Ksign
//

import SwiftUI
import CoreData
import AltSourceKit
import UIKit

enum KiraAppStoreSection: String, CaseIterable, Identifiable {
    case myStore
    case oneSource
    case premium
    case liveSources

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .myStore:
            return "المتجر"
        case .oneSource:
            return "التحديثات"
        case .premium:
            return "بريميوم"
        case .liveSources:
            return "المصادر"
        }
    }


    var icon: String {
        switch self {
        case .myStore:
            return "storefront.fill"
        case .oneSource:
            return "sparkles"
        case .premium:
            return "crown.fill"
        case .liveSources:
            return "globe.desk"
        }
    }
}

enum KiraAppCategory: String, CaseIterable, Identifiable {
    case all
    case social
    case entertainment
    case tools
    case studyAI
    case games
    case other

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .all:
            return "الكل"
        case .social:
            return "تواصل"
        case .entertainment:
            return "ترفيه"
        case .tools:
            return "أدوات"
        case .studyAI:
            return "دراسة وذكاء اصطناعي"
        case .games:
            return "ألعاب"
        case .other:
            return "أخرى"
        }
    }

    static var filterCases: [KiraAppCategory] {
        [.all, .social, .entertainment, .tools, .studyAI, .games, .other]
    }

    func matches(app: ASRepository.App) -> Bool {
        if self == .all {
            return true
        }

        let category = Self.normalized(app.category ?? "")

        if category.isEmpty {
            return self == .other
        }

        switch self {
        case .all:
            return true

        case .social:
            return Self.matches(category, aliases: [
                "تواصل",
                "اجتماعي",
                "سوشل",
                "social",
                "communication",
                "communications",
                "network",
                "networking"
            ])

        case .entertainment:
            return Self.matches(category, aliases: [
                "ترفيه",
                "entertainment",
                "media",
                "video",
                "movies",
                "movie"
            ])

        case .tools:
            return Self.matches(category, aliases: [
                "أدوات",
                "ادوات",
                "اداة",
                "أداة",
                "tools",
                "tool",
                "utilities",
                "utility",
                "productivity"
            ])

        case .studyAI:
            return Self.matches(category, aliases: [
                "دراسة",
                "تعليم",
                "ذكاء",
                "ذكاء اصطناعي",
                "ai",
                "artificial intelligence",
                "education",
                "study",
                "learning"
            ])

        case .games:
            return Self.matches(category, aliases: [
                "ألعاب",
                "العاب",
                "لعبة",
                "game",
                "games",
                "gaming"
            ])

        case .other:
            if Self.matches(category, aliases: [
                "أخرى",
                "اخرى",
                "other",
                "others",
                "misc",
                "miscellaneous",
                "1"
            ]) {
                return true
            }

            let known: [KiraAppCategory] = [.social, .entertainment, .tools, .studyAI, .games]
            return !known.contains { $0.matches(app: app) }
        }
    }

    private static func matches(_ category: String, aliases: [String]) -> Bool {
        let normalizedAliases = aliases.map { normalized($0) }

        return normalizedAliases.contains { alias in
            category == alias || category.contains(alias)
        }
    }

    private static func normalized(_ value: String) -> String {
        value
            .lowercased()
            .replacingOccurrences(of: "أ", with: "ا")
            .replacingOccurrences(of: "إ", with: "ا")
            .replacingOccurrences(of: "آ", with: "ا")
            .replacingOccurrences(of: "ى", with: "ي")
            .replacingOccurrences(of: "ة", with: "ه")
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct KiraCategoryFilterBar: View {
    @Binding var selectedCategory: KiraAppCategory

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(KiraAppCategory.filterCases) { category in
                    Button {
                        selectedCategory = category
                    } label: {
                        Text(category.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(selectedCategory == category ? .white : .primary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background {
                                Capsule(style: .continuous)
                                    .fill(
                                        selectedCategory == category
                                        ? Color.accentColor
                                        : Color(uiColor: .secondarySystemBackground)
                                    )
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
            .padding(.top, 6)
            .padding(.bottom, 2)
        }
    }
}

struct KiraAppStoreSectionBar: View {
    @Binding var selectedSectionRawValue: String

    let countText: (KiraAppStoreSection) -> String
    var onLongPressSection: () -> Void = {}

    private var selectedSection: KiraAppStoreSection {
        KiraAppStoreSection(rawValue: selectedSectionRawValue) ?? .myStore
    }

    var body: some View {
        HStack(spacing: 8) {
            ForEach(KiraAppStoreSection.allCases) { section in
                Button {
                    selectedSectionRawValue = section.rawValue
                } label: {
                    VStack(spacing: 3) {
                        Text(section.title)
                            .font(.caption.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)

                        Text(countText(section))
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .foregroundStyle(isSelected(section) ? .white.opacity(0.9) : .secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .padding(.vertical, 4)
                    .background {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(
                                isSelected(section)
                                ? Color.accentColor
                                : Color(uiColor: .secondarySystemBackground)
                            )
                    }
                    .foregroundStyle(isSelected(section) ? .white : .primary)
                }
                .buttonStyle(.plain)
                .simultaneousGesture(
                    LongPressGesture(minimumDuration: 0.45)
                        .onEnded { _ in
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            onLongPressSection()
                        }
                )
            }
        }
        .padding(.horizontal)
        .padding(.top, 8)
        .padding(.bottom, 6)
    }

    private func isSelected(_ section: KiraAppStoreSection) -> Bool {
        selectedSection == section
    }
}

@MainActor
final class KiraFavoritesStore: ObservableObject {
    static let shared = KiraFavoritesStore()

    @Published private(set) var favoriteIDs: Set<String> = []

    private let storageKey = "KiraStore.favorite.apps.v1"

    private init() {
        let saved = UserDefaults.standard.stringArray(forKey: storageKey) ?? []
        favoriteIDs = Set(saved)
    }

    var hasFavorites: Bool {
        !favoriteIDs.isEmpty
    }

    func isFavorite(_ app: ASRepository.App) -> Bool {
        favoriteIDs.contains(Self.favoriteID(for: app))
    }

    func toggle(_ app: ASRepository.App) {
        let id = Self.favoriteID(for: app)

        if favoriteIDs.contains(id) {
            favoriteIDs.remove(id)
        } else {
            favoriteIDs.insert(id)
        }

        save()
    }

    func remove(_ app: ASRepository.App) {
        favoriteIDs.remove(Self.favoriteID(for: app))
        save()
    }

    private func save() {
        UserDefaults.standard.set(Array(favoriteIDs), forKey: storageKey)
    }

    nonisolated static func favoriteID(for app: ASRepository.App) -> String {
        let bundle = app.id?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() ?? ""

        let downloadURL = app.currentDownloadUrl?
            .absoluteString
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() ?? ""

        let name = app.currentName
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        if !bundle.isEmpty && !downloadURL.isEmpty {
            return "\(bundle)|\(downloadURL)"
        }

        if !bundle.isEmpty {
            return bundle
        }

        if !downloadURL.isEmpty {
            return downloadURL
        }

        return name
    }
}

@MainActor
final class KiraFavoritesViewModel: ObservableObject {
    @Published var favoriteRepositories: [ASRepository] = []
    @Published var isPreparing = false

    private var generation = 0

    func rebuildFavorites(
        repositories: [ASRepository],
        favoriteIDs: Set<String>
    ) {
        generation += 1
        let token = generation

        guard !favoriteIDs.isEmpty else {
            favoriteRepositories = []
            isPreparing = false
            return
        }

        isPreparing = true

        let ids = favoriteIDs
        let repositoriesSnapshot = repositories

        Task {
            let result = await Swift.Task.detached(priority: .userInitiated) {
                repositoriesSnapshot.compactMap { source -> ASRepository? in
                    var copy = source

                    copy.apps = source.apps.filter { app in
                        ids.contains(KiraFavoritesStore.favoriteID(for: app))
                    }

                    return copy.apps.isEmpty ? nil : copy
                }
            }.value

            guard generation == token else { return }

            favoriteRepositories = result
            isPreparing = false
        }
    }
}

struct KiraFavoritesView: View {
    @ObservedObject private var favorites = KiraFavoritesStore.shared
    @StateObject private var viewModel = KiraFavoritesViewModel()

    let repositories: [ASRepository]

    @State private var searchText = ""
    @State private var sortOption: SourceAppsView.SortOption = .default
    @State private var sortAscending = true
    @State private var selectedRoute: SourceAppsView.SourceAppRoute?

    var body: some View {
        Group {
            if viewModel.isPreparing {
                ProgressView()
            } else if viewModel.favoriteRepositories.isEmpty {
                if #available(iOS 17, *) {
                    ContentUnavailableView {
                        Label("لا توجد مفضلة", systemImage: "heart")
                    } description: {
                        Text("افتح أي تطبيق واضغط زر القلب حتى يظهر هنا.")
                    }
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "heart")
                            .font(.largeTitle)

                        Text("لا توجد مفضلة")
                            .font(.headline)

                        Text("افتح أي تطبيق واضغط زر القلب حتى يظهر هنا.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                }
            } else {
                SourceAppsTableRepresentableView(
                    sources: viewModel.favoriteRepositories,
                    searchText: $searchText,
                    sortOption: $sortOption,
                    sortAscending: $sortAscending,
                    categoryFilter: .all,
                    onSelect: { route in
                        selectedRoute = route
                    }
                )
            }
        }
        .navigationTitle("المفضلة")
        .searchable(text: $searchText, placement: .platform())
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    ForEach(SourceAppsView.SortOption.allCases, id: \.rawValue) { option in
                        Button(option.displayName) {
                            if sortOption == option {
                                sortAscending.toggle()
                            } else {
                                sortOption = option
                                sortAscending = true
                            }
                        }
                    }
                } label: {
                    Image(systemName: "line.3.horizontal.decrease")
                }
                .disabled(viewModel.favoriteRepositories.isEmpty)
            }
        }
        .task(id: favorites.favoriteIDs) {
            viewModel.rebuildFavorites(
                repositories: repositories,
                favoriteIDs: favorites.favoriteIDs
            )
        }
        .navigationDestinationIfAvailable(item: $selectedRoute) { route in
            SourceAppsDetailView(source: route.source, app: route.app)
        }
    }
}

struct AppstoreView: View {
    @Environment(\.scenePhase) private var scenePhase

    @State private var selectedSectionRawValue = KiraAppStoreSection.myStore.rawValue

    @State private var myStoreSearchText = ""
    @State private var oneSourceSearchText = ""
    @State private var premiumSearchText = ""

    @State private var myStoreCategory: KiraAppCategory = .all
    @State private var oneSourceCategory: KiraAppCategory = .all
    @State private var premiumCategory: KiraAppCategory = .all

    @StateObject private var liveSourcesViewModel = SourcesViewModel.shared
    @StateObject private var masterStoreViewModel = MasterStoreViewModel()

    @State private var isDisplayModeEnabled = false
    @State private var isDisplayModeControlVisible = false

    @FetchRequest(
        entity: AltSource.entity(),
        sortDescriptors: [NSSortDescriptor(keyPath: \AltSource.name, ascending: true)],
        animation: .snappy
    ) private var sources: FetchedResults<AltSource>

    // فحص مباشر ومستمر لأقسام الإنترنت. إذا طلب سابق ما خلص، الـ ViewModel يمنع التكرار.
    private let onlineRefreshTimer = Timer.publish(
        every: 15,
        on: .main,
        in: .common
    ).autoconnect()

    private var selectedSection: KiraAppStoreSection {
        KiraAppStoreSection(rawValue: selectedSectionRawValue) ?? .myStore
    }

    private func resetAppStoreSectionToDefault() {
        selectedSectionRawValue = KiraAppStoreSection.myStore.rawValue
    }

    var body: some View {
        ZStack {
            appStoreContent
        }
        .task {
            await masterStoreViewModel.loadLocalFile()
            await loadSelectedSection(refresh: true)
            preloadSectionCounts(forceRefresh: true)
        }
        .task(id: selectedSectionRawValue) {
            await loadSelectedSection(refresh: true)
        }
        .task(id: Array(sources)) {
            await liveSourcesViewModel.fetchSources(sources)
        }
        .onReceive(onlineRefreshTimer) { _ in
            guard scenePhase == .active else { return }

            Task {
                // نفحص القسمين دائماً، مو بس القسم المفتوح، حتى العدد والبيانات تتحدث أولاً بأول.
                await masterStoreViewModel.loadOnlineSource(refresh: true)
                await masterStoreViewModel.loadPremiumSources(refresh: true)
            }
        }
        .onAppear {
            resetAppStoreSectionToDefault()
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .inactive || newPhase == .background {
                clearSearchTexts()
            } else if newPhase == .active {
                resetAppStoreSectionToDefault()
            }
        }
        .toolbar(isDisplayModeEnabled ? .hidden : .visible, for: .tabBar)
        .onDisappear {
            clearSearchTexts()
            isDisplayModeEnabled = false
            isDisplayModeControlVisible = false
        }
    }

    private var appStoreContent: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if isDisplayModeControlVisible {
                    displayModeToggleButton
                }

                KiraAppStoreSectionBar(
                    selectedSectionRawValue: $selectedSectionRawValue,
                    countText: { section in
                        sectionCountText(for: section)
                    },
                    onLongPressSection: {
                        isDisplayModeControlVisible = true
                    }
                )

                switch selectedSection {
                case .myStore:
                    MasterStoreAppsView(
                        repository: masterStoreViewModel.localRepository,
                        isLoading: masterStoreViewModel.isLoadingLocal,
                        errorMessage: masterStoreViewModel.localError,
                        emptyText: "لم يتم تحميل ملف المتجر الداخلي.",
                        searchText: $myStoreSearchText,
                        selectedCategory: $myStoreCategory,
                        refreshAction: {
                            await masterStoreViewModel.loadLocalFile(force: true)
                        }
                    )
                    .id("myStore")

                case .oneSource:
                    MasterStoreAppsView(
                        repository: masterStoreViewModel.onlineRepository,
                        isLoading: masterStoreViewModel.isLoadingOnline,
                        errorMessage: masterStoreViewModel.onlineError,
                        emptyText: "لم يتم تحميل سورس التحديثات من الإنترنت.",
                        searchText: $oneSourceSearchText,
                        selectedCategory: $oneSourceCategory,
                        refreshAction: {
                            await masterStoreViewModel.loadOnlineSource(refresh: true)
                        },
                        cacheEpoch: masterStoreViewModel.onlineRepositoryVersion
                    )
                    .id("oneSource")

                case .premium:
                    MasterStoreAppsView(
                        repository: masterStoreViewModel.premiumRepository,
                        isLoading: masterStoreViewModel.isLoadingPremium,
                        errorMessage: masterStoreViewModel.premiumError,
                        emptyText: "لم يتم تحميل مصادر بريميوم من الإنترنت.",
                        searchText: $premiumSearchText,
                        selectedCategory: $premiumCategory,
                        refreshAction: {
                            await masterStoreViewModel.loadPremiumSources(refresh: true)
                        },
                        cacheEpoch: masterStoreViewModel.premiumRepositoryVersion
                    )
                    .id("premium")

                case .liveSources:
                    SourceAppsView(
                        fromAppStore: true,
                        object: Array(sources),
                        viewModel: liveSourcesViewModel
                    )
                    .id("liveSources")
                }
            }
            .navigationTitle("KiraStore")
            .background(Color(uiColor: .systemBackground).ignoresSafeArea())
        }
    }

    private var displayModeToggleButton: some View {
        HStack {
            Spacer()

            Button {
                isDisplayModeEnabled.toggle()
                isDisplayModeControlVisible = false
            } label: {
                Label(
                    isDisplayModeEnabled ? "إلغاء وضع العرض" : "وضع العرض",
                    systemImage: isDisplayModeEnabled
                    ? "arrow.up.left.and.arrow.down.right"
                    : "arrow.down.right.and.arrow.up.left"
                )
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background {
                    Capsule(style: .continuous)
                        .fill(Color.accentColor)
                }
            }
            .buttonStyle(.plain)

            Spacer()
        }
        .padding(.horizontal)
        .padding(.top, 6)
        .padding(.bottom, 2)
    }

    private func clearSearchTexts() {
        myStoreSearchText = ""
        oneSourceSearchText = ""
        premiumSearchText = ""
    }

    private func preloadSectionCounts(forceRefresh: Bool = false) {
        let currentSection = selectedSection

        if currentSection != .oneSource {
            Task {
                await masterStoreViewModel.loadOnlineSource(refresh: forceRefresh)
            }
        }

        if currentSection != .premium {
            Task {
                await masterStoreViewModel.loadPremiumSources(refresh: forceRefresh)
            }
        }
    }

    private func sectionCountText(for section: KiraAppStoreSection) -> String {
        let count: Int
        let isLoading: Bool

        switch section {
        case .myStore:
            count = masterStoreViewModel.localRepository?.apps.count ?? 0
            isLoading = masterStoreViewModel.isLoadingLocal

        case .oneSource:
            count = masterStoreViewModel.onlineRepository?.apps.count ?? 0
            isLoading = masterStoreViewModel.isLoadingOnline

        case .premium:
            count = masterStoreViewModel.premiumRepository?.apps.count ?? 0
            isLoading = masterStoreViewModel.isLoadingPremium

        case .liveSources:
            count = liveSourcesViewModel.sources.values.reduce(0) { partialResult, repository in
                partialResult + repository.apps.count
            }
            isLoading = !liveSourcesViewModel.isFinished && count == 0
        }

        if isLoading && count == 0 {
            return "..."
        }

        return "\(count) تطبيق"
    }

    private func loadSelectedSection(refresh: Bool) async {
        switch selectedSection {
        case .myStore:
            await masterStoreViewModel.loadLocalFile(force: refresh)

        case .oneSource:
            await masterStoreViewModel.loadOnlineSource(refresh: refresh)

        case .premium:
            await masterStoreViewModel.loadPremiumSources(refresh: refresh)

        case .liveSources:
            if refresh {
                liveSourcesViewModel.clearCache()
                await liveSourcesViewModel.fetchSources(sources, refresh: true)
            } else {
                await liveSourcesViewModel.fetchSources(sources)
            }
        }
    }
}

struct MasterStoreAppsView: View {
    @AppStorage("KiraStore.masterStore.sortOptionRawValue")
    private var sortOptionRawValue = SourceAppsView.SortOption.default.rawValue

    @AppStorage("KiraStore.masterStore.sortAscending")
    private var sortAscending = true

    @ObservedObject private var favorites = KiraFavoritesStore.shared

    let repository: ASRepository?
    let isLoading: Bool
    let errorMessage: String?
    let emptyText: String
    @Binding var searchText: String
    @Binding var selectedCategory: KiraAppCategory
    let refreshAction: () async -> Void
    var cacheEpoch: Int = 0

    @State private var sortOption: SourceAppsView.SortOption = .default
    @State private var selectedRoute: SourceAppsView.SourceAppRoute?
    @State private var isFavoritesPresented = false
    @State private var isTableBuilding = false

    private var repositories: [ASRepository] {
        guard let repository else {
            return []
        }

        return [repository]
    }

    var body: some View {
        VStack(spacing: 0) {
            KiraCategoryFilterBar(selectedCategory: $selectedCategory)

            ZStack {
                if !repositories.isEmpty {
                    SourceAppsTableRepresentableView(
                        sources: repositories,
                        searchText: $searchText,
                        sortOption: $sortOption,
                        sortAscending: $sortAscending,
                        categoryFilter: selectedCategory,
                        onSelect: { route in
                            selectedRoute = route
                        },
                        onBuildingStateChanged: { building in
                            isTableBuilding = building
                        },
                        cacheEpoch: cacheEpoch
                    )

                    // يبين بس أول مرة تنبني فيها القائمة لمصدر جديد (مو محفوظ بالكاش)،
                    // حتى ما تضل الشاشة فاضية بلا أي إشارة إنها تتحمل.
                    if isTableBuilding {
                        ProgressView()
                            .controlSize(.large)
                    }
                } else {
                    emptyState
                }
            }
        }
        .searchable(text: $searchText, placement: .platform())
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                NavigationLink {
                    SourcesView()
                } label: {
                    Text("المصادر")
                }
            }

            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    isFavoritesPresented = true
                } label: {
                    Image(systemName: favorites.hasFavorites ? "heart.fill" : "heart")
                }
            }

            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    Task {
                        await refreshAction()
                    }
                } label: {
                    Image(systemName: "arrow.trianglehead.2.counterclockwise.rotate.90")
                }
            }

            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    sortActions()
                } label: {
                    Image(systemName: "line.3.horizontal.decrease")
                }
            }
        }
        .onAppear {
            sortOption = SourceAppsView.SortOption(rawValue: sortOptionRawValue) ?? .default
        }
        .onChange(of: sortOption) { newValue in
            sortOptionRawValue = newValue.rawValue
        }
        .sheet(isPresented: $isFavoritesPresented) {
            NavigationStack {
                KiraFavoritesView(repositories: repositories)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("إغلاق") {
                                isFavoritesPresented = false
                            }
                        }
                    }
            }
        }
        .navigationDestinationIfAvailable(item: $selectedRoute) { route in
            SourceAppsDetailView(source: route.source, app: route.app)
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if #available(iOS 17, *) {
            ContentUnavailableView {
                if isLoading {
                    ProgressView()
                    Text(.localized("Fetching..."))
                } else {
                    Label("No Apps", systemImage: "tray")
                }
            } description: {
                Text(errorMessage ?? emptyText)
            }
        } else {
            VStack(spacing: 12) {
                if isLoading {
                    ProgressView()
                }

                Text(errorMessage ?? emptyText)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding()
            }
        }
    }

    @ViewBuilder
    private func sortActions() -> some View {
        Section(.localized("Filter by")) {
            ForEach(SourceAppsView.SortOption.allCases, id: \.rawValue) { option in
                sortButton(for: option)
            }
        }
    }

    private func sortButton(for option: SourceAppsView.SortOption) -> some View {
        Button {
            if sortOption == option {
                sortAscending.toggle()
            } else {
                sortOption = option
                sortAscending = true
            }
        } label: {
            HStack {
                Text(option.displayName)
                Spacer()

                if sortOption == option {
                    Image(systemName: sortAscending ? "chevron.up" : "chevron.down")
                }
            }
        }
    }
}
