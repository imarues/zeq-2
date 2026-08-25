//
//  LoadlyUploadManager.swift
//  Ksign
//
//  Adds direct IPA upload support to Loadly with real URLSession upload progress.
//

import Foundation
import SwiftUI
import Combine

final class LoadlyUploadManager: NSObject, ObservableObject, URLSessionTaskDelegate {
    @Published var isUploading: Bool = false
    @Published var progress: Double = 0
    @Published var uploadedBytes: Int64 = 0
    @Published var totalBytes: Int64 = 0
    @Published var statusMessage: String = "جاهز للرفع"
    @Published var resultURL: URL?
    @Published var errorMessage: String?

    private let apiKey = "56cd7164318ef8c1ff83d98356cbb5b0"
    private let uploadURL = URL(string: "https://api.loadly.io/apiv2/app/upload")!

    private var currentTask: URLSessionUploadTask?
    private var multipartTempURL: URL?

    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 60 * 10
        config.timeoutIntervalForResource = 60 * 60
        config.waitsForConnectivity = true
        config.allowsConstrainedNetworkAccess = true
        config.allowsExpensiveNetworkAccess = true
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    deinit {
        cleanupMultipartFile()
        session.invalidateAndCancel()
    }

    @MainActor
    func upload(app: AppInfoPresentable) {
        guard !isUploading else { return }
        resultURL = nil
        errorMessage = nil
        progress = 0
        uploadedBytes = 0
        totalBytes = 0
        statusMessage = "جاري تجهيز ملف الرفع..."

        do {
            let ipaURL = try Self.resolveIPAURL(for: app)
            guard FileManager.default.fileExists(atPath: ipaURL.path) else {
                throw LoadlyUploadError.fileNotFound
            }
            guard ipaURL.pathExtension.lowercased() == "ipa" else {
                throw LoadlyUploadError.notIPA
            }

            let boundary = "Boundary-\(UUID().uuidString)"
            let multipartURL = try Self.makeMultipartBodyFile(
                ipaURL: ipaURL,
                boundary: boundary,
                apiKey: apiKey,
                displayName: app.name
            )
            multipartTempURL = multipartURL

            var request = URLRequest(url: uploadURL)
            request.httpMethod = "POST"
            request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
            request.setValue("application/json", forHTTPHeaderField: "Accept")

            isUploading = true
            statusMessage = "جاري رفع التطبيق إلى Loadly..."

            let task = session.uploadTask(with: request, fromFile: multipartURL) { [weak self] data, response, error in
                self?.handleUploadCompletion(data: data, response: response, error: error)
            }
            currentTask = task
            task.resume()
        } catch {
            finishWithError(error.localizedDescription)
        }
    }

    @MainActor
    func cancel() {
        currentTask?.cancel()
        currentTask = nil
        isUploading = false
        statusMessage = "تم إلغاء الرفع"
        cleanupMultipartFile()
    }

    private func handleUploadCompletion(data: Data?, response: URLResponse?, error: Error?) {
        if let error = error as NSError?, error.code == NSURLErrorCancelled {
            return
        }
        if let error {
            finishWithError(error.localizedDescription)
            return
        }

        guard let http = response as? HTTPURLResponse else {
            finishWithError("لم يصل رد صحيح من Loadly")
            return
        }

        guard (200...299).contains(http.statusCode) else {
            let body = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            finishWithError("فشل الرفع. كود السيرفر: \(http.statusCode)\n\(body)")
            return
        }

        guard let data, !data.isEmpty else {
            finishWithError("اكتمل الطلب لكن Loadly لم يرجع رابط")
            return
        }

        do {
            let url = try Self.parseShareURL(from: data)
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.progress = 1
                self.statusMessage = "تم الرفع بنجاح"
                self.isUploading = false
                self.resultURL = url
                self.currentTask = nil
                self.cleanupMultipartFile()
            }
        } catch {
            let raw = String(data: data, encoding: .utf8) ?? ""
            finishWithError("اكتمل الرفع لكن تعذر استخراج الرابط.\n\(error.localizedDescription)\n\(raw)")
        }
    }

    private func finishWithError(_ message: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isUploading = false
            self.statusMessage = "فشل الرفع"
            self.errorMessage = message
            self.currentTask = nil
            self.cleanupMultipartFile()
        }
    }

    private func cleanupMultipartFile() {
        if let multipartTempURL {
            try? FileManager.default.removeItem(at: multipartTempURL)
        }
        multipartTempURL = nil
    }

    // MARK: - URLSessionTaskDelegate

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didSendBodyData bytesSent: Int64,
        totalBytesSent: Int64,
        totalBytesExpectedToSend: Int64
    ) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.uploadedBytes = totalBytesSent
            self.totalBytes = max(totalBytesExpectedToSend, 0)
            if totalBytesExpectedToSend > 0 {
                self.progress = min(max(Double(totalBytesSent) / Double(totalBytesExpectedToSend), 0), 1)
            }
            self.statusMessage = "جاري رفع التطبيق إلى Loadly..."
        }
    }
}

private extension LoadlyUploadManager {
    static func resolveIPAURL(for app: AppInfoPresentable) throws -> URL {
        if let signed = app as? Signed, let source = signed.source {
            return source
        }
        if let imported = app as? Imported, let source = imported.source {
            return source
        }
        guard let url = Storage.shared.getIPAPath(for: app) else {
            throw LoadlyUploadError.fileNotFound
        }
        return url
    }

    static func makeMultipartBodyFile(
        ipaURL: URL,
        boundary: String,
        apiKey: String,
        displayName: String?
    ) throws -> URL {
        let fm = FileManager.default
        let tempURL = fm.temporaryDirectory
            .appendingPathComponent("LoadlyUpload_\(UUID().uuidString).tmp")
        fm.createFile(atPath: tempURL.path, contents: nil)

        let output = try FileHandle(forWritingTo: tempURL)
        defer { try? output.close() }

        func write(_ string: String) throws {
            try output.write(contentsOf: Data(string.utf8))
        }

        func addField(name: String, value: String) throws {
            try write("--\(boundary)\r\n")
            try write("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n")
            try write("\(value)\r\n")
        }

        try addField(name: "_api_key", value: apiKey)
        try addField(name: "buildInstallType", value: "1")
        try addField(name: "buildInstallDate", value: "2")
        try addField(
            name: "buildUpdateDescription",
            value: "Uploaded from KiraSign - \(displayName ?? ipaURL.deletingPathExtension().lastPathComponent) - \(UUID().uuidString)"
        )

        let baseName = (displayName?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
        ? displayName!
        : ipaURL.deletingPathExtension().lastPathComponent
        let safeName = baseName
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        let uploadFileName = "\(safeName)-\(UUID().uuidString).ipa"

        try write("--\(boundary)\r\n")
        try write("Content-Disposition: form-data; name=\"file\"; filename=\"\(uploadFileName)\"\r\n")
        try write("Content-Type: application/octet-stream\r\n\r\n")

        let input = try FileHandle(forReadingFrom: ipaURL)
        defer { try? input.close() }
        while true {
            guard let chunk = try input.read(upToCount: 1024 * 1024), !chunk.isEmpty else { break }
            try output.write(contentsOf: chunk)
        }

        try write("\r\n--\(boundary)--\r\n")
        return tempURL
    }

    static func parseShareURL(from data: Data) throws -> URL {
        let jsonObject = try JSONSerialization.jsonObject(with: data)
        guard let json = jsonObject as? [String: Any] else {
            throw LoadlyUploadError.invalidResponse
        }

        if let code = json["code"] as? Int, code != 0, code != 200 {
            let message = (json["message"] as? String) ?? (json["msg"] as? String) ?? "رد Loadly غير ناجح"
            throw LoadlyUploadError.server(message)
        }

        let dataDict = json["data"] as? [String: Any]
        var searchScopes: [[String: Any]] = []
        if let dataDict = dataDict { searchScopes.append(dataDict) }
        searchScopes.append(json)

        let keys = [
            "buildShortcutUrl",
            "buildShortcutURL",
            "buildUrl",
            "buildURL",
            "appShortcutUrl",
            "appShortcutURL",
            "shortcutUrl",
            "shortcutURL"
        ]

        for scope in searchScopes {
            for key in keys {
                if let raw = scope[key] as? String,
                   let url = normalizedShareURL(from: raw) {
                    return url
                }
            }
        }

        for scope in searchScopes {
            if let buildKey = scope["buildKey"] as? String,
               let url = normalizedShareURL(from: buildKey) {
                return url
            }
            if let buildKey = scope["build_key"] as? String,
               let url = normalizedShareURL(from: buildKey) {
                return url
            }
        }

        throw LoadlyUploadError.missingURL
    }

    static func normalizedShareURL(from rawValue: String) -> URL? {
        let raw = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return nil }

        if raw.lowercased().hasPrefix("http://") || raw.lowercased().hasPrefix("https://") {
            return URL(string: raw)
        }

        if raw.lowercased().hasPrefix("loadly.io/") || raw.lowercased().hasPrefix("i.loadly.io/") {
            return URL(string: "https://\(raw)")
        }

        let cleaned = raw.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return URL(string: "https://loadly.io/\(cleaned)")
    }
}

enum LoadlyUploadError: LocalizedError {
    case fileNotFound
    case notIPA
    case invalidResponse
    case missingURL
    case server(String)

    var errorDescription: String? {
        switch self {
        case .fileNotFound:
            return "لم يتم العثور على ملف IPA لهذا التطبيق"
        case .notIPA:
            return "الملف المحدد ليس بصيغة IPA"
        case .invalidResponse:
            return "رد Loadly غير مفهوم"
        case .missingURL:
            return "Loadly لم يرجع رابط التطبيق"
        case .server(let message):
            return message
        }
    }
}
