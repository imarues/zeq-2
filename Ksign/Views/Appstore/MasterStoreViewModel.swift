import Foundation
import AltSourceKit

@MainActor
final class MasterStoreViewModel: ObservableObject {
    @Published var localRepository: ASRepository?
    @Published var onlineRepository: ASRepository?
    @Published var premiumRepository: ASRepository?
    @Published var homeRecentRepository: ASRepository?

    // يزيد فقط لما نجيب نسخة جديدة فعليًا من الشبكة (مو من نفس المحتوى المخزن).
    // نستخدمه كمفتاح كاش بمستوى الجدول حتى ما نعرض نتيجة قديمة بعد تحديث حقيقي.
    @Published var onlineRepositoryVersion = 0
    @Published var premiumRepositoryVersion = 0

    @Published var isLoadingLocal = false
    @Published var isLoadingOnline = false
    @Published var isLoadingPremium = false
    @Published var isLoadingHomeRecent = false

    @Published var localError: String?
    @Published var onlineError: String?
    @Published var premiumError: String?
    @Published var homeRecentError: String?

    // مصادر قسم "التحديثات" حصراً وبنفس هذا الترتيب.
    private let onlineSourceURLs: [URL] = [
        URL(string: "https://repo-ikiraplus.pages.dev/cyp.json")!,
        URL(string: "https://repo-ikiraplus.pages.dev/fest.json")!,
        URL(string: "https://repo-ikiraplus.pages.dev/develek.json")!,
        URL(string: "https://repo-ikiraplus.pages.dev/AppTesters.json")!,
        URL(string: "https://repo-ikiraplus.pages.dev/plus.json")!
    ]

    // مصادر قسم "بريميوم" حصراً وبنفس هذا الترتيب.
    private let premiumSourceURLs: [URL] = [
        URL(string: "https://ikiraplus.pages.dev/IPA-AR.json")!,
        URL(string: "https://repo-ikiraplus.pages.dev/multi.json")!,
        URL(string: "https://repo-ikiraplus.pages.dev/iraq.json")!
    ]

    // مصادر قسم "مضاف مؤخراً" بالرئيسية: مصادر البريميوم + مصادر إضافية.
    private let homeRecentSourceURLs: [URL] = [
        URL(string: "https://ikiraplus.pages.dev/IPA-AR.json")!,
        URL(string: "https://repo-ikiraplus.pages.dev/multi.json")!,
        URL(string: "https://repo-ikiraplus.pages.dev/iraq.json")!,
        URL(string: "https://repo-ikiraplus.pages.dev/fest.json")!,
        URL(string: "https://repo-ikiraplus.pages.dev/develek.json")!,
        URL(string: "https://repo-ikiraplus.pages.dev/AppTesters.json")!
    ]

    // نخلي فحص الكاش سريع جداً لأن أقسام الإنترنت لازم تشوف آخر نسخة من السورسات دائماً.
    // الفحص اليدوي والمؤقت التلقائي يتجاوزون هذا الشرط تماماً عن طريق refresh: true.
    private let onlineRefreshInterval: TimeInterval = 1
    private let onlineLastUpdateKey = "KiraStore.onlineIndex.lastUpdatedAt.v4"
    private let premiumLastUpdateKey = "KiraStore.premiumIndex.lastUpdatedAt.v2"
    private let homeRecentLastUpdateKey = "KiraStore.homeRecentIndex.lastUpdatedAt.v1"

    // بعض السورسات كبيرة جداً و GitHub Raw/الشبكة البطيئة ممكن تحتاج أكثر من 8 ثواني.
    // إذا انتهى الطلب بسرعة قبل اكتماله كان التطبيق يرجع للكاش القديم ويبين كأنه ما جاب الجديد.
    private let requestTimeout: TimeInterval = 20

    // نضمن إن أول ما يفتح التطبيق يصير فحص فعلي للسورسات مرة وحدة بغض النظر
    // عن آخر وقت تحديث، حتى لو الكاش المحلي لسه "فريش" حسب المؤقت العادي.
    // بعد أول فحص، يرجع يشتغل بالمنطق العادي (فحص كل 30 دقيقة).
    private var hasCheckedOnlineOnLaunch = false
    private var hasCheckedPremiumOnLaunch = false
    private var hasCheckedHomeRecentOnLaunch = false

    private func onlineCacheURL(for index: Int) -> URL {
        FileManager.default
            .urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("kirastore-updates-source-\(index)-v4.json")
    }

    private func premiumCacheURL(for index: Int) -> URL {
        FileManager.default
            .urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("kirastore-premium-source-\(index)-v2.json")
    }

    private func homeRecentCacheURL(for index: Int) -> URL {
        FileManager.default
            .urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("kirastore-home-recent-source-\(index)-v1.json")
    }

    func loadLocalFile(force: Bool = false) async {
        if isLoadingLocal { return }
        if localRepository != nil, !force { return }

        isLoadingLocal = true
        localError = nil

        defer {
            isLoadingLocal = false
        }

        do {
            let repository = try await loadBundledRepository()
            localRepository = repository
        } catch {
            localError = error.localizedDescription
        }
    }

    func loadOnlineSource(refresh: Bool = false) async {
        if isLoadingOnline { return }

        isLoadingOnline = true
        onlineError = nil

        defer {
            isLoadingOnline = false
        }

        if onlineRepository == nil,
           let cachedRepository = try? await loadOnlineRepositoryFromDisk() {
            onlineRepository = cachedRepository
        }

        // أول فحص بهالجلسة: نتجاوز شرط "الكاش فريش" ونتحقق من السورسات فعليًا،
        // حتى لو آخر تحديث كان قبل دقايق. الكاش المعروض بالأعلى يضل ظاهر للمستخدم
        // طول فترة الفحص (ما نشيله)، وبس إذا رجع شي جديد نبدله.
        let shouldForceCheck = refresh || !hasCheckedOnlineOnLaunch
        hasCheckedOnlineOnLaunch = true

        if !shouldForceCheck, onlineRepository != nil, isOnlineCacheFresh {
            return
        }

        do {
            let entries = try await fetchOnlineSourceData()
            let cacheURLs = onlineSourceURLs.indices.map { onlineCacheURL(for: $0) }
            let oldData = (try? await Self.loadExistingDataFromDisk(cacheURLs)) ?? []

            for entry in entries {
                try await Self.saveData(entry.data, to: onlineCacheURL(for: entry.index))
            }

            let mergedData = try await Self.loadExistingDataFromDisk(cacheURLs)
            let repository = try await Self.decodeOnlineRepository(from: mergedData)

            onlineRepository = repository

            if !Self.sameDataList(oldData, mergedData) {
                onlineRepositoryVersion += 1
            }

            markOnlineCacheUpdated()
        } catch {
            if onlineRepository == nil {
                onlineError = error.localizedDescription
            }
        }
    }

    func loadPremiumSources(refresh: Bool = false) async {
        if isLoadingPremium { return }

        isLoadingPremium = true
        premiumError = nil

        defer {
            isLoadingPremium = false
        }

        if premiumRepository == nil,
           let cachedRepository = try? await loadPremiumRepositoryFromDisk() {
            premiumRepository = cachedRepository
        }

        let shouldForceCheck = refresh || !hasCheckedPremiumOnLaunch
        hasCheckedPremiumOnLaunch = true

        if !shouldForceCheck, premiumRepository != nil, isPremiumCacheFresh {
            return
        }

        do {
            let cacheURLs = premiumSourceURLs.indices.map { premiumCacheURL(for: $0) }
            let oldData = (try? await Self.loadExistingDataFromDisk(cacheURLs)) ?? []
            var latestDataByIndex: [Int: Data] = [:]

            for (index, url) in cacheURLs.enumerated() {
                if let data = try? Data(contentsOf: url, options: [.mappedIfSafe]) {
                    latestDataByIndex[index] = data
                }
            }

            let entries = try await fetchPremiumSourceData { partialEntries in
                for entry in partialEntries {
                    latestDataByIndex[entry.index] = entry.data
                }

                let partialData = self.premiumSourceURLs.indices.compactMap { latestDataByIndex[$0] }
                guard !partialData.isEmpty else { return }

                do {
                    self.premiumRepository = try await Self.decodePremiumRepository(from: partialData)
                    self.premiumRepositoryVersion += 1
                } catch {
                    // نتجاهل أي مصدر جزئي خربان ونكمل انتظار باقي المصادر.
                }
            }

            for entry in entries {
                try await Self.saveData(entry.data, to: premiumCacheURL(for: entry.index))
            }

            let mergedData = self.premiumSourceURLs.indices.compactMap { latestDataByIndex[$0] }
            let repository = try await Self.decodePremiumRepository(from: mergedData)

            premiumRepository = repository

            if !Self.sameDataList(oldData, mergedData) {
                premiumRepositoryVersion += 1
            }

            markPremiumCacheUpdated()
        } catch {
            if premiumRepository == nil {
                premiumError = error.localizedDescription
            }
        }
    }

    func loadHomeRecentSources(refresh: Bool = false) async {
        if isLoadingHomeRecent { return }

        isLoadingHomeRecent = true
        homeRecentError = nil

        defer {
            isLoadingHomeRecent = false
        }

        if homeRecentRepository == nil,
           let cachedRepository = try? await loadHomeRecentRepositoryFromDisk() {
            homeRecentRepository = cachedRepository
        }

        let shouldForceCheck = refresh || !hasCheckedHomeRecentOnLaunch
        hasCheckedHomeRecentOnLaunch = true

        if !shouldForceCheck, homeRecentRepository != nil, isHomeRecentCacheFresh {
            return
        }

        do {
            let cacheURLs = homeRecentSourceURLs.indices.map { homeRecentCacheURL(for: $0) }
            var latestDataByIndex: [Int: Data] = [:]

            for (index, url) in cacheURLs.enumerated() {
                if let data = try? Data(contentsOf: url, options: [.mappedIfSafe]) {
                    latestDataByIndex[index] = data
                }
            }

            let entries = try await fetchHomeRecentSourceData { partialEntries in
                for entry in partialEntries {
                    latestDataByIndex[entry.index] = entry.data
                }

                let partialData = self.homeRecentSourceURLs.indices.compactMap { latestDataByIndex[$0] }
                guard !partialData.isEmpty else { return }

                do {
                    self.homeRecentRepository = try await Self.decodePremiumRepository(from: partialData)
                } catch {
                    // نتجاهل أي مصدر جزئي خربان ونكمل انتظار باقي المصادر.
                }
            }

            for entry in entries {
                try await Self.saveData(entry.data, to: homeRecentCacheURL(for: entry.index))
            }

            let mergedData = self.homeRecentSourceURLs.indices.compactMap { latestDataByIndex[$0] }
            let repository = try await Self.decodePremiumRepository(from: mergedData)

            homeRecentRepository = repository
            markHomeRecentCacheUpdated()
        } catch {
            if homeRecentRepository == nil {
                homeRecentError = error.localizedDescription
            }
        }
    }

    private func loadBundledRepository() async throws -> ASRepository {
        guard let url = bundledIndexURL() else {
            throw NSError(
                domain: "KiraStore",
                code: 404,
                userInfo: [
                    NSLocalizedDescriptionKey: "kirastore-index.json غير موجود داخل التطبيق"
                ]
            )
        }

        return try await Self.loadRepositoryFromDisk(url)
    }

    private func bundledIndexURL() -> URL? {
        Bundle.main.url(forResource: "kirastore-index", withExtension: "json") ??
        Bundle.main.url(forResource: "kirastore-index", withExtension: "json", subdirectory: "Resources")
    }

    private func fetchOnlineSourceData() async throws -> [(index: Int, data: Data)] {
        try await fetchSourceData(
            from: onlineSourceURLs,
            errorPrefix: "فشل تحميل التحديثات",
            emptyMessage: "لم يتم تحميل أي مصدر من مصادر التحديثات"
        )
    }

    private func fetchPremiumSourceData(
        onPartialResults: (@MainActor ([(index: Int, data: Data)]) async -> Void)? = nil
    ) async throws -> [(index: Int, data: Data)] {
        try await fetchSourceData(
            from: premiumSourceURLs,
            errorPrefix: "فشل تحميل بريميوم",
            emptyMessage: "لم يتم تحميل أي مصدر من مصادر بريميوم",
            onPartialResults: onPartialResults
        )
    }

    private func fetchHomeRecentSourceData(
        onPartialResults: (@MainActor ([(index: Int, data: Data)]) async -> Void)? = nil
    ) async throws -> [(index: Int, data: Data)] {
        try await fetchSourceData(
            from: homeRecentSourceURLs,
            errorPrefix: "فشل تحميل مضاف مؤخراً",
            emptyMessage: "لم يتم تحميل أي مصدر من مصادر مضاف مؤخراً",
            onPartialResults: onPartialResults
        )
    }

    private func fetchSourceData(
        from urls: [URL],
        errorPrefix: String,
        emptyMessage: String,
        onPartialResults: (@MainActor ([(index: Int, data: Data)]) async -> Void)? = nil
    ) async throws -> [(index: Int, data: Data)] {
        let timeout = requestTimeout
        var results: [(index: Int, data: Data)] = []

        await withTaskGroup(of: (index: Int, data: Data)?.self) { group in
            for (index, url) in urls.enumerated() {
                group.addTask {
                    do {
                        let data = try await Self.fetchRemoteIndexData(
                            from: url,
                            timeout: timeout,
                            errorPrefix: errorPrefix
                        )

                        return (index, data)
                    } catch {
                        return nil
                    }
                }
            }

            for await result in group {
                if let result {
                    results.append(result)
                    results.sort { $0.index < $1.index }
                    await onPartialResults?(results)
                }
            }
        }

        results.sort { $0.index < $1.index }

        if results.isEmpty {
            throw NSError(
                domain: "KiraStore",
                code: 404,
                userInfo: [
                    NSLocalizedDescriptionKey: emptyMessage
                ]
            )
        }

        return results
    }

    private var isOnlineCacheFresh: Bool {
        guard let lastUpdate = UserDefaults.standard.object(forKey: onlineLastUpdateKey) as? Date else {
            return false
        }

        return Date().timeIntervalSince(lastUpdate) < onlineRefreshInterval
    }

    private var isPremiumCacheFresh: Bool {
        guard let lastUpdate = UserDefaults.standard.object(forKey: premiumLastUpdateKey) as? Date else {
            return false
        }

        return Date().timeIntervalSince(lastUpdate) < onlineRefreshInterval
    }

    private var isHomeRecentCacheFresh: Bool {
        guard let lastUpdate = UserDefaults.standard.object(forKey: homeRecentLastUpdateKey) as? Date else {
            return false
        }

        return Date().timeIntervalSince(lastUpdate) < onlineRefreshInterval
    }

    private func loadOnlineRepositoryFromDisk() async throws -> ASRepository {
        let urls = onlineSourceURLs.indices.map { onlineCacheURL(for: $0) }
        let data = try await Self.loadExistingDataFromDisk(urls)
        return try await Self.decodeOnlineRepository(from: data)
    }

    private func loadPremiumRepositoryFromDisk() async throws -> ASRepository {
        let urls = premiumSourceURLs.indices.map { premiumCacheURL(for: $0) }
        let data = try await Self.loadExistingDataFromDisk(urls)
        return try await Self.decodePremiumRepository(from: data)
    }

    private func loadHomeRecentRepositoryFromDisk() async throws -> ASRepository {
        let urls = homeRecentSourceURLs.indices.map { homeRecentCacheURL(for: $0) }
        let data = try await Self.loadExistingDataFromDisk(urls)
        return try await Self.decodePremiumRepository(from: data)
    }

    private func markOnlineCacheUpdated() {
        UserDefaults.standard.set(Date(), forKey: onlineLastUpdateKey)
    }

    private func markPremiumCacheUpdated() {
        UserDefaults.standard.set(Date(), forKey: premiumLastUpdateKey)
    }

    private func markHomeRecentCacheUpdated() {
        UserDefaults.standard.set(Date(), forKey: homeRecentLastUpdateKey)
    }

    nonisolated private static func decodeRepository(from data: Data) throws -> ASRepository {
        let decoder = JSONDecoder()
        return try decoder.decode(ASRepository.self, from: data)
    }

    nonisolated private static func decodeOnlineRepository(from data: [Data]) async throws -> ASRepository {
        try await decodeMergedRepository(
            from: data,
            id: "kirastore-updates",
            name: "التحديثات",
            subtitle: "Updated Apps",
            description: "Merged apps from selected KiraStore update sources.",
            emptyMessage: "مصادر التحديثات لا تحتوي تطبيقات صالحة"
        )
    }

    nonisolated private static func decodePremiumRepository(from data: [Data]) async throws -> ASRepository {
        try await decodeMergedRepository(
            from: data,
            id: "kirastore-premium",
            name: "بريميوم",
            subtitle: "Premium Apps",
            description: "Merged premium apps from selected KiraStore sources.",
            emptyMessage: "مصادر بريميوم لا تحتوي تطبيقات صالحة"
        )
    }

    nonisolated private static func decodeMergedRepository(
        from data: [Data],
        id: String,
        name: String,
        subtitle: String,
        description: String,
        emptyMessage: String
    ) async throws -> ASRepository {
        try await Task.detached(priority: .userInitiated) {
            let repositories = data.compactMap { try? decodeRepository(from: $0) }

            guard let firstRepository = repositories.first else {
                throw NSError(
                    domain: "KiraStore",
                    code: 44521,
                    userInfo: [
                        NSLocalizedDescriptionKey: emptyMessage
                    ]
                )
            }

            var mergedRepository = firstRepository
            mergedRepository.id = id
            mergedRepository.name = name
            mergedRepository.subtitle = subtitle
            mergedRepository.description = description
            mergedRepository.apps = uniqueApps(
                repositories.flatMap { $0.apps }
            )

            return mergedRepository
        }.value
    }

    nonisolated private static func uniqueApps(_ apps: [ASRepository.App]) -> [ASRepository.App] {
        var seenIDs = Set<String>()
        var result: [ASRepository.App] = []

        for app in apps {
            let bundleID = app.id?
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased() ?? ""

            let downloadURL = app.currentDownloadUrl?
                .absoluteString
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased() ?? ""

            let name = app.currentName
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()

            let uniqueID = [bundleID, downloadURL, name]
                .filter { !$0.isEmpty }
                .joined(separator: "|")

            let finalID = uniqueID.isEmpty ? app.uuid.uuidString : uniqueID

            guard !seenIDs.contains(finalID) else {
                continue
            }

            seenIDs.insert(finalID)
            result.append(app)
        }

        return result
    }

    nonisolated private static func fetchRemoteIndexData(
        from url: URL,
        timeout: TimeInterval,
        errorPrefix: String
    ) async throws -> Data {
        let requestURL = cacheBustedURL(url)

        var request = URLRequest(url: requestURL)
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.timeoutInterval = timeout
        request.setValue("no-cache, no-store, must-revalidate", forHTTPHeaderField: "Cache-Control")
        request.setValue("no-cache", forHTTPHeaderField: "Pragma")
        request.setValue("0", forHTTPHeaderField: "Expires")
        request.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
        request.setValue("KiraStore/1.0", forHTTPHeaderField: "User-Agent")

        let configuration = URLSessionConfiguration.ephemeral
        configuration.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = timeout
        configuration.timeoutIntervalForResource = timeout
        configuration.waitsForConnectivity = true

        let session = URLSession(configuration: configuration)
        defer {
            session.finishTasksAndInvalidate()
        }

        let (data, response) = try await session.data(for: request)

        if let httpResponse = response as? HTTPURLResponse,
           !(200...299).contains(httpResponse.statusCode) {
            throw NSError(
                domain: "KiraStore",
                code: httpResponse.statusCode,
                userInfo: [
                    NSLocalizedDescriptionKey: "\(errorPrefix): HTTP \(httpResponse.statusCode)"
                ]
            )
        }

        return data
    }


    nonisolated private static func cacheBustedURL(_ url: URL) -> URL {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url
        }

        var queryItems = components.queryItems ?? []
        queryItems.removeAll { $0.name == "kirastore_cache_bust" }
        queryItems.append(
            URLQueryItem(
                name: "kirastore_cache_bust",
                value: String(Int(Date().timeIntervalSince1970 * 1000))
            )
        )
        components.queryItems = queryItems

        return components.url ?? url
    }

    nonisolated private static func sameDataList(_ lhs: [Data], _ rhs: [Data]) -> Bool {
        guard lhs.count == rhs.count else { return false }

        return zip(lhs, rhs).allSatisfy { left, right in
            left == right
        }
    }

    nonisolated private static func loadRepositoryFromDisk(_ url: URL) async throws -> ASRepository {
        try await Task.detached(priority: .userInitiated) {
            let data = try Data(contentsOf: url, options: [.mappedIfSafe])
            return try decodeRepository(from: data)
        }.value
    }

    nonisolated private static func loadExistingDataFromDisk(_ urls: [URL]) async throws -> [Data] {
        try await Task.detached(priority: .userInitiated) {
            let data = urls.compactMap { url in
                try? Data(contentsOf: url, options: [.mappedIfSafe])
            }

            if data.isEmpty {
                throw NSError(
                    domain: "KiraStore",
                    code: 404,
                    userInfo: [
                        NSLocalizedDescriptionKey: "لا يوجد كاش محفوظ للمصادر"
                    ]
                )
            }

            return data
        }.value
    }

    nonisolated private static func saveData(_ data: Data, to url: URL) async throws {
        try await Task.detached(priority: .utility) {
            let folder = url.deletingLastPathComponent()

            try FileManager.default.createDirectory(
                at: folder,
                withIntermediateDirectories: true
            )

            try data.write(to: url, options: .atomic)
        }.value
    }
}
