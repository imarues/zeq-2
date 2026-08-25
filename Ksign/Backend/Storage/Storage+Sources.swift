//
//  Storage+Sources.swift
//  Feather
//
//  Created by samara on 12.04.2025.
//

import CoreData
import AltSourceKit

// MARK: - Display Model (UI Safe)
struct SourceDisplay {
    let name: String
    let iconURL: URL?
    let identifier: String
}

// MARK: - Class extension: Sources
extension Storage {

    /// ⚠️ Raw data (internal use only)
    func getSources() -> [AltSource] {
        let request: NSFetchRequest<AltSource> = AltSource.fetchRequest()
        return (try? context.fetch(request)) ?? []
    }

    /// ✅ UI SAFE: use this instead of getSources() in SwiftUI
    func getDisplaySources() -> [SourceDisplay] {
        let sources = getSources()

        return sources.map {
            SourceDisplay(
                name: $0.name ?? "Unknown Source",
                iconURL: $0.iconURL,
                identifier: $0.identifier ?? ""
            )
        }
    }

    func addSource(
        _ url: URL,
        name: String? = "Unknown",
        identifier: String,
        iconURL: URL? = nil,
        deferSave: Bool = false,
        isBuiltIn: Bool = false,
        completion: @escaping (Error?) -> Void
    ) {
        if sourceExists(identifier) {
            completion(nil)
            print("ignoring \(identifier)")
            return
        }

        let new = AltSource(context: context)
        new.name = name
        new.date = Date()
        new.identifier = identifier

        // 🔐 URL محفوظ داخليًا فقط (لا يُعرض في UI)
        new.sourceURL = url

        new.iconURL = iconURL
        new.setValue(isBuiltIn, forKey: "isBuiltIn")

        do {
            if !deferSave {
                try context.save()
            }
            completion(nil)
        } catch {
            completion(error)
        }
    }

    func addSource(
        _ url: URL,
        repository: ASRepository,
        id: String = "",
        deferSave: Bool = false,
        isBuiltIn: Bool = false,
        completion: @escaping (Error?) -> Void
    ) {
        addSource(
            url,
            name: repository.name,
            identifier: !id.isEmpty
                ? id
                : (repository.id ?? url.absoluteString),
            iconURL: repository.currentIconURL,
            deferSave: deferSave,
            isBuiltIn: isBuiltIn,
            completion: completion
        )
    }

    func addSources(
        repos: [URL: ASRepository],
        completion: @escaping (Error?) -> Void
    ) {
        for (url, repo) in repos {
            addSource(
                url,
                repository: repo,
                deferSave: true,
                completion: { error in
                    if let error {
                        completion(error)
                    }
                }
            )
        }

        saveContext()
        completion(nil)
    }

    func addBuiltInSources() {
        let builtInSourceURLs = [
            "https://fastsign.dev/repo.lite.json",
            "https://fastsign.dev/repo.json",
            "https://repository.apptesters.org",
            "https://ipa.cypwn.xyz/cypwn.json",
            "https://source.ryuksign.com",
            "https://repo-ikiraplus.pages.dev/Sidelix.json",
        ]

        // ✅ تحميل متوازي بدل serial — أسرع بكثير عند التشغيل الأول
        let group = DispatchGroup()
        for urlString in builtInSourceURLs {
            group.enter()
            FR.handleSource(urlString) {
                group.leave()
            }
        }
    }

    func deleteSource(for source: AltSource) {
        context.delete(source)
        saveContext()
    }

    func sourceExists(_ identifier: String) -> Bool {
        let fetchRequest: NSFetchRequest<AltSource> = AltSource.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "identifier == %@", identifier)

        do {
            let count = try context.count(for: fetchRequest)
            return count > 0
        } catch {
            print("Error checking if repository exists: \(error)")
            return false
        }
    }
}
