//
//  SourcesViewModel.swift
//  Feather
//
//  Created by samara on 30.04.2025.
//
import Foundation
import AltSourceKit
import SwiftUI
import NimbleJSON

// MARK: - Class
final class SourcesViewModel: ObservableObject, @unchecked Sendable {
    static let shared = SourcesViewModel()

    typealias RepositoryDataHandler = Result<ASRepository, Error>

    private let _dataService = NBFetchService()

    // ✅ مدة صلاحية الكاش (5 دقائق)
    private let _cacheTTL: TimeInterval = 5 * 60
    // ✅ كاش البيانات مع وقت التحميل
    private var _cache: [URL: (repo: ASRepository, loadedAt: Date)] = [:]
    // ✅ timeout لكل طلب (8 ثواني) - مخفّض عشان سورس واحد بطيء/ميت
    // ما يأخر باقي السورسات السريعة عن الظهور
    private let _requestTimeout: TimeInterval = 8

    var isFinished = true
    @Published var sources: [AltSource: ASRepository] = [:]

    // MARK: - Cache Helpers

    private func _cachedRepo(for url: URL) -> ASRepository? {
        guard let entry = _cache[url] else { return nil }
        // إذا انتهت صلاحية الكاش نرجع nil
        if Date().timeIntervalSince(entry.loadedAt) > _cacheTTL { return nil }
        return entry.repo
    }

    private func _storeCache(for url: URL, repo: ASRepository) {
        _cache[url] = (repo: repo, loadedAt: Date())
    }

    func clearCache() {
        _cache = [:]
    }

    // MARK: - Fetch

    func fetchSources(_ sources: FetchedResults<AltSource>, refresh: Bool = false) async {
        guard isFinished else { return }

        // ✅ إذا مو refresh، نشيك إذا الكاش كافي ونعرض بيانات الكاش فوراً
        if !refresh {
            let allCached = sources.allSatisfy { source in
                guard let url = source.sourceURL else { return false }
                return _cachedRepo(for: url) != nil
            }

            if allCached {
                await MainActor.run {
                    var result: [AltSource: ASRepository] = [:]
                    for source in sources {
                        if let url = source.sourceURL, let repo = _cachedRepo(for: url) {
                            result[source] = repo
                        }
                    }
                    self.sources = result
                }
                return
            }
        }

        isFinished = false
        defer { isFinished = true }

        // ✅ عرض الكاش الموجود فوراً بينما يتحمل الجديد
        await MainActor.run {
            var result: [AltSource: ASRepository] = [:]
            for source in sources {
                if let url = source.sourceURL, let cached = _cachedRepo(for: url) {
                    result[source] = cached
                }
            }
            if !result.isEmpty {
                self.sources = result
            } else {
                self.sources = [:]
            }
        }

        let sourcesArray = Array(sources)

        // ✅ نفلتر فقط السورسات اللي محتاجة تحميل جديد
        let sourcesToFetch = sourcesArray.filter { source in
            guard let url = source.sourceURL else { return false }
            if refresh { return true }
            return _cachedRepo(for: url) == nil
        }

        // ⚡️ نجيب كل السورسات بالتوازي الكامل بنفس الوقت (بدون batches متسلسلة)
        // وننشر (UI) فور وصول كل سورس بمفرده، بدل الانتظار لباقي السورسات
        await withTaskGroup(of: Void.self) { group in
            for source in sourcesToFetch {
                group.addTask { [weak self] in
                    guard let self, let url = source.sourceURL else { return }

                    // ✅ طلب مع timeout مستقل لكل سورس
                    let repo = await self._fetchWithTimeout(url: url)

                    guard let repo else { return }

                    // 🔥 تحديث الكاش + الواجهة سوا على MainActor (يحمي من race condition
                    // بين عدة tasks متوازية) وفور انتهاء هذا السورس بمفرده - ما ننتظر الباقي
                    await MainActor.run {
                        self._storeCache(for: url, repo: repo)
                        self.sources[source] = repo
                    }
                }
            }

            // ننتظر خلوص كل التاسكات (بالخلفية) بدون ما يأخر العرض،
            // لأن كل تاسك يحدّث الواجهة بمفرده فور انتهائه
            await group.waitForAll()
        }
    }

    // MARK: - Fetch with Timeout

    private func _fetchWithTimeout(url: URL) async -> ASRepository? {
        await withCheckedContinuation { continuation in
            // ✅ timeout task
            var resumed = false
            let timeoutTask = DispatchWorkItem {
                if !resumed {
                    resumed = true
                    continuation.resume(returning: nil)
                }
            }
            DispatchQueue.global().asyncAfter(
                deadline: .now() + _requestTimeout,
                execute: timeoutTask
            )

            _dataService.fetch(from: url) { (result: RepositoryDataHandler) in
                timeoutTask.cancel()
                if !resumed {
                    resumed = true
                    switch result {
                    case .success(let repo):
                        continuation.resume(returning: repo)
                    case .failure:
                        continuation.resume(returning: nil)
                    }
                }
            }
        }
    }
}
