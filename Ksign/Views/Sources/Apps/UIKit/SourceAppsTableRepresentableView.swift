//
//  SourceAppsTableView.swift
//  Feather
//

import SwiftUI
import UIKit
import AltSourceKit

struct SourceAppsTableRepresentableView: UIViewRepresentable {
    var sources: [ASRepository]
    @Binding var searchText: String
    @Binding var sortOption: SourceAppsView.SortOption
    @Binding var sortAscending: Bool
    var categoryFilter: KiraAppCategory = .all
    var onSelect: (SourceAppsView.SourceAppRoute) -> Void
    /// يُستدعى true وقت أول بناء فعلي (بدون كاش) وfalse بعد ما يخلص، حتى تعرض الواجهة مؤشر تحميل بدل شاشة فاضية.
    var onBuildingStateChanged: ((Bool) -> Void)? = nil
    /// عداد يزيد بس لما البيانات تتحدث فعليًا من الشبكة (مو من نفس المحتوى المخزن).
    /// لازم يوصل من الـ ViewModel (onlineRepositoryVersion / premiumRepositoryVersion)
    /// حتى الكاش المحلي بهالجدول يتجاوز ويبني نسخة جديدة، وما يعرض نتيجة قديمة.
    var cacheEpoch: Int = 0

    func makeUIView(context: Context) -> UITableView {
        let tableView = UITableView(frame: .zero, style: .plain)
        tableView.delegate = context.coordinator
        tableView.dataSource = context.coordinator
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "AppCell")
        tableView.register(UITableViewHeaderFooterView.self, forHeaderFooterViewReuseIdentifier: "SectionHeader")

        if #available(iOS 17, *) {
            tableView.allowsSelection = true
        } else {
            tableView.allowsSelection = false
        }

        tableView.alpha = 1
        tableView.contentInsetAdjustmentBehavior = .never
        tableView.contentInset = .zero
        tableView.scrollIndicatorInsets = .zero
        tableView.tableHeaderView = UIView(frame: .zero)
        tableView.tableFooterView = UIView(frame: .zero)
        tableView.backgroundColor = .clear

        if #available(iOS 15.0, *) {
            tableView.sectionHeaderTopPadding = 0
        }

        context.coordinator.uiTableView = tableView
        context.coordinator.scheduleFullRebuild(debounce: 0, animated: false)

        return tableView
    }

    func updateUIView(_ tableView: UITableView, context: Context) {
        context.coordinator.uiTableView = tableView
        context.coordinator.onBuildingStateChanged = onBuildingStateChanged
        tableView.contentInsetAdjustmentBehavior = .never
        tableView.contentInset.top = 0
        tableView.scrollIndicatorInsets.top = 0

        let newSignature = Self.sourcesSignature(sources, cacheEpoch: cacheEpoch)
        let sourcesChanged = context.coordinator.sourcesSignature != newSignature
        let searchChanged = context.coordinator.searchText != searchText
        let sortOptionChanged = context.coordinator.sortOption != sortOption
        let sortDirectionChanged = context.coordinator.sortAscending != sortAscending
        let categoryChanged = context.coordinator.categoryFilter != categoryFilter

        context.coordinator.sources = sources
        context.coordinator.sourcesSignature = newSignature
        context.coordinator.searchText = searchText
        context.coordinator.sortOption = sortOption
        context.coordinator.sortAscending = sortAscending
        context.coordinator.categoryFilter = categoryFilter

        if sourcesChanged {
            context.coordinator.scheduleFullRebuild(debounce: 0, animated: false)
        } else if searchChanged || sortOptionChanged || sortDirectionChanged || categoryChanged {
            let delay: TimeInterval = searchChanged ? 0.12 : 0
            context.coordinator.scheduleRecalculate(debounce: delay, animated: false)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(
            sources: sources,
            sourcesSignature: Self.sourcesSignature(sources, cacheEpoch: cacheEpoch),
            searchText: searchText,
            sortOption: sortOption,
            sortAscending: sortAscending,
            categoryFilter: categoryFilter,
            onSelect: onSelect,
            onBuildingStateChanged: onBuildingStateChanged
        )
    }

    private static func sourcesSignature(_ sources: [ASRepository], cacheEpoch: Int) -> String {
        let base = sources.map { source in
            let first = source.apps.first?.currentUniqueId ?? ""
            let last = source.apps.last?.currentUniqueId ?? ""
            return "\(source.id ?? source.name ?? "source"):\(source.apps.count):\(first):\(last)"
        }
        .joined(separator: "|")

        return "\(base)#epoch:\(cacheEpoch)"
    }
}

extension SourceAppsTableRepresentableView {
    final class Coordinator: NSObject, UITableViewDataSource, UITableViewDelegate {
        struct AppEntry {
            let source: ASRepository
            let app: ASRepository.App
            let searchBlob: String
            let sortName: String
            let date: Date?
        }

        struct Snapshot {
            var flatApps: [AppEntry] = []
            var groupedByName: [String: [AppEntry]] = [:]
            var groupedByDate: [String: [AppEntry]] = [:]
            var sectionTitles: [String] = []
        }

        var sources: [ASRepository]
        var sourcesSignature: String
        var searchText: String
        var sortOption: SourceAppsView.SortOption
        var sortAscending: Bool
        var categoryFilter: KiraAppCategory
        let onSelect: (SourceAppsView.SourceAppRoute) -> Void
        var onBuildingStateChanged: ((Bool) -> Void)?

        weak var uiTableView: UITableView?

        private let workQueue = DispatchQueue(
            label: "KiraStore.AppTable.FilterQueue",
            qos: .userInitiated
        )

        // كاش على مستوى النوع (يعيش أطول من الـ Coordinator نفسه) حتى لو SwiftUI دمّر
        // الـ UIViewRepresentable بسبب .id() عند تبديل التبويبات، ما نعيد بناء نفس
        // البيانات من الصفر ونعرض شاشة فاضية بينتها.
        private static var entriesCache: [String: [AppEntry]] = [:]

        private var generation = 0
        private var allEntries: [AppEntry] = []
        private var snapshot = Snapshot()
        private var isBuildingInitial = false

        init(
            sources: [ASRepository],
            sourcesSignature: String,
            searchText: String,
            sortOption: SourceAppsView.SortOption,
            sortAscending: Bool,
            categoryFilter: KiraAppCategory,
            onSelect: @escaping (SourceAppsView.SourceAppRoute) -> Void,
            onBuildingStateChanged: ((Bool) -> Void)? = nil
        ) {
            self.sources = sources
            self.sourcesSignature = sourcesSignature
            self.searchText = searchText
            self.sortOption = sortOption
            self.sortAscending = sortAscending
            self.categoryFilter = categoryFilter
            self.onSelect = onSelect
            self.onBuildingStateChanged = onBuildingStateChanged
            super.init()
        }

        func scheduleFullRebuild(debounce: TimeInterval, animated: Bool) {
            generation += 1
            let token = generation

            let capturedSources = sources
            let capturedSignature = sourcesSignature
            let capturedSearch = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let capturedOption = sortOption
            let capturedAscending = sortAscending
            let capturedCategory = categoryFilter

            // إذا نفس البيانات (نفس signature) موجودة بالكاش من قبل، نبنيها فورًا على
            // الـ main بدون أي انتظار أو وميض فاضي (مثلاً عند رجوعك لنفس التبويب).
            if let cachedEntries = Self.entriesCache[capturedSignature] {
                let newSnapshot = Self.makeSnapshot(
                    entries: cachedEntries,
                    searchText: capturedSearch,
                    sortOption: capturedOption,
                    sortAscending: capturedAscending,
                    categoryFilter: capturedCategory
                )

                self.allEntries = cachedEntries
                self.snapshot = newSnapshot
                self.uiTableView?.reloadData()
                setBuilding(false)
                return
            }

            setBuilding(true)

            DispatchQueue.main.asyncAfter(deadline: .now() + debounce) { [weak self] in
                guard let self else { return }
                guard self.generation == token else { return }

                self.workQueue.async { [weak self] in
                    guard let self else { return }

                    let entries = Self.buildEntries(from: capturedSources)

                    let newSnapshot = Self.makeSnapshot(
                        entries: entries,
                        searchText: capturedSearch,
                        sortOption: capturedOption,
                        sortAscending: capturedAscending,
                        categoryFilter: capturedCategory
                    )

                    DispatchQueue.main.async {
                        // سقف بسيط حتى لا يتراكم الكاش بلا حدود مع تحديثات المصادر
                        // على مدى فترة استخدام طويلة للتطبيق.
                        if Self.entriesCache.count >= 8 {
                            Self.entriesCache.removeAll()
                        }
                        Self.entriesCache[capturedSignature] = entries

                        // إذا فيه جيل أحدث شغال (طلب بناء جديد وصل بعدنا)، خليه هو يتحكم
                        // بحالة التحميل ولا نلغيها من تحتة.
                        guard self.generation == token else { return }

                        self.allEntries = entries
                        self.snapshot = newSnapshot
                        self.uiTableView?.reloadData()
                        self.setBuilding(false)
                    }
                }
            }
        }

        private func setBuilding(_ value: Bool) {
            guard isBuildingInitial != value else { return }
            isBuildingInitial = value
            onBuildingStateChanged?(value)
        }

        func scheduleRecalculate(debounce: TimeInterval, animated: Bool) {
            generation += 1
            let token = generation

            let entries = allEntries
            let capturedSearch = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let capturedOption = sortOption
            let capturedAscending = sortAscending
            let capturedCategory = categoryFilter

            DispatchQueue.main.asyncAfter(deadline: .now() + debounce) { [weak self] in
                guard let self else { return }
                guard self.generation == token else { return }

                self.workQueue.async { [weak self] in
                    guard let self else { return }

                    let newSnapshot = Self.makeSnapshot(
                        entries: entries,
                        searchText: capturedSearch,
                        sortOption: capturedOption,
                        sortAscending: capturedAscending,
                        categoryFilter: capturedCategory
                    )

                    DispatchQueue.main.async {
                        guard self.generation == token else { return }

                        self.snapshot = newSnapshot
                        self.uiTableView?.reloadData()
                    }
                }
            }
        }

        private static func buildEntries(from sources: [ASRepository]) -> [AppEntry] {
            sources.flatMap { source in
                source.apps.map { app in
                    let searchBlob = [
                        app.name,
                        app.currentName,
                        app.subtitle,
                        app.description,
                        app.localizedDescription,
                        app.category
                    ]
                    .compactMap { $0 }
                    .joined(separator: " ")
                    .lowercased()

                    return AppEntry(
                        source: source,
                        app: app,
                        searchBlob: searchBlob,
                        sortName: app.name?.lowercased() ?? app.currentName.lowercased(),
                        date: app.currentDate?.date
                    )
                }
            }
        }

        private static func makeSnapshot(
            entries: [AppEntry],
            searchText: String,
            sortOption: SourceAppsView.SortOption,
            sortAscending: Bool,
            categoryFilter: KiraAppCategory
        ) -> Snapshot {
            let normalizedSearch = searchText.lowercased()

            let filtered = entries.filter { entry in
                let matchesCategory = categoryFilter.matches(app: entry.app)

                let matchesSearch =
                    normalizedSearch.isEmpty ||
                    entry.searchBlob.range(
                        of: normalizedSearch,
                        options: [.caseInsensitive, .diacriticInsensitive]
                    ) != nil

                return matchesCategory && matchesSearch
            }

            var result = Snapshot()

            switch sortOption {
            case .default:
                result.flatApps = sortAscending ? filtered : Array(filtered.reversed())
                return result

            case .date:
                let sorted = filtered.sorted {
                    let d1 = $0.date ?? .distantPast
                    let d2 = $1.date ?? .distantPast
                    return sortAscending ? (d1 < d2) : (d1 > d2)
                }

                let formatter = DateFormatter()
                formatter.dateFormat = "MMMM d, yyyy"

                let grouped = Dictionary(grouping: sorted) {
                    ($0.date ?? .distantPast).stripTime()
                }

                let sortedDates = grouped.keys.sorted {
                    sortAscending ? ($0 > $1) : ($0 < $1)
                }

                result.groupedByDate = grouped.reduce(into: [:]) { partialResult, pair in
                    let key = formatter.string(from: pair.key)
                    partialResult[key] = pair.value
                }

                result.sectionTitles = sortedDates.map { formatter.string(from: $0) }
                result.flatApps = sorted
                return result

            case .name:
                let sorted = filtered.sorted {
                    let comparison = $0.sortName.localizedCaseInsensitiveCompare($1.sortName) == .orderedAscending
                    return sortAscending ? comparison : !comparison
                }

                result.groupedByName = Dictionary(grouping: sorted) {
                    guard let firstChar = $0.sortName
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                        .first else {
                        return "#"
                    }

                    return firstChar.isLetter ? String(firstChar).uppercased() : "#"
                }

                result.sectionTitles = result.groupedByName.keys.sorted {
                    if $0 == "#" { return false }
                    if $1 == "#" { return true }
                    return sortAscending ? ($0 < $1) : ($0 > $1)
                }

                result.flatApps = sorted
                return result
            }
        }

        private func entry(at indexPath: IndexPath) -> AppEntry? {
            switch sortOption {
            case .default:
                guard snapshot.flatApps.indices.contains(indexPath.row) else { return nil }
                return snapshot.flatApps[indexPath.row]

            case .name:
                guard snapshot.sectionTitles.indices.contains(indexPath.section) else { return nil }
                let title = snapshot.sectionTitles[indexPath.section]
                let rows = snapshot.groupedByName[title] ?? []
                guard rows.indices.contains(indexPath.row) else { return nil }
                return rows[indexPath.row]

            case .date:
                guard snapshot.sectionTitles.indices.contains(indexPath.section) else { return nil }
                let title = snapshot.sectionTitles[indexPath.section]
                let rows = snapshot.groupedByDate[title] ?? []
                guard rows.indices.contains(indexPath.row) else { return nil }
                return rows[indexPath.row]
            }
        }

        func numberOfSections(in tableView: UITableView) -> Int {
            switch sortOption {
            case .default:
                return 1
            case .name, .date:
                return snapshot.sectionTitles.count
            }
        }

        func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
            switch sortOption {
            case .default:
                return snapshot.flatApps.count

            case .name:
                guard snapshot.sectionTitles.indices.contains(section) else { return 0 }
                return snapshot.groupedByName[snapshot.sectionTitles[section]]?.count ?? 0

            case .date:
                guard snapshot.sectionTitles.indices.contains(section) else { return 0 }
                return snapshot.groupedByDate[snapshot.sectionTitles[section]]?.count ?? 0
            }
        }

        func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
            let cell = tableView.dequeueReusableCell(withIdentifier: "AppCell", for: indexPath)

            guard let entry = entry(at: indexPath) else {
                cell.contentConfiguration = nil
                return cell
            }

            cell.contentConfiguration = UIHostingConfiguration {
                SourceAppsCellView(source: entry.source, app: entry.app)
            }

            return cell
        }

        func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
            guard #available(iOS 17, *) else { return }

            tableView.deselectRow(at: indexPath, animated: true)

            guard let entry = entry(at: indexPath) else {
                return
            }

            onSelect(
                SourceAppsView.SourceAppRoute(
                    source: entry.source,
                    app: entry.app
                )
            )
        }

        func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
            guard sortOption != .default else { return nil }
            guard snapshot.sectionTitles.indices.contains(section) else { return nil }

            let title = snapshot.sectionTitles[section]

            let headerView = UIHostingConfiguration {
                HStack {
                    Text(title)
                    Spacer()
                }
                .font(.headline)
                .padding(.vertical, 2)
            }

            return headerView.makeContentView()
        }

        func sectionIndexTitles(for tableView: UITableView) -> [String]? {
            sortOption == .name ? snapshot.sectionTitles : nil
        }

        func tableView(
            _ tableView: UITableView,
            sectionForSectionIndexTitle title: String,
            at index: Int
        ) -> Int {
            snapshot.sectionTitles.firstIndex(of: title) ?? 0
        }

        func tableView(
            _ tableView: UITableView,
            contextMenuConfigurationForRowAt indexPath: IndexPath,
            point: CGPoint
        ) -> UIContextMenuConfiguration? {
            guard let entry = entry(at: indexPath) else {
                return nil
            }

            return UIContextMenuConfiguration(
                identifier: nil,
                previewProvider: nil
            ) { _ in
                let downloadsMenu = UIMenu(
                    title: .localized("Previous Versions"),
                    image: UIImage(systemName: "square.and.arrow.down.on.square"),
                    children: self.contextActions(
                        for: entry.app,
                        with: { version in
                            if let url = version {
                                _ = DownloadManager.shared.startDownload(
                                    from: url,
                                    id: entry.app.currentUniqueId
                                )
                            }
                        },
                        image: UIImage(systemName: "arrow.down")
                    )
                )

                return UIMenu(children: [downloadsMenu])
            }
        }

        private func contextActions(
            for app: ASRepository.App,
            with action: @escaping (URL?) -> Void,
            image: UIImage?
        ) -> [UIAction] {
            if let versions = app.versions, !versions.isEmpty {
                return versions.map { version in
                    UIAction(
                        title: version.version,
                        image: image
                    ) { _ in
                        action(version.downloadURL)
                    }
                }
            } else {
                return [
                    UIAction(
                        title: app.currentVersion ?? "",
                        image: image
                    ) { _ in
                        action(app.currentDownloadUrl)
                    }
                ]
            }
        }
    }
}
