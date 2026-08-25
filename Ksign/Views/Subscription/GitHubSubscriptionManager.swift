import Foundation
import CryptoKit
import SwiftUI

struct KiraSubscriptionTicket: Codable, Equatable {
    let code: String
    let codeHash: String
    let codeNumber: Int?
    let subscriberName: String
    let phoneNumber: String
    let deviceName: String
    let expiresAt: Date
    let activatedAt: Date
    let lastCheckedAt: Date
    let isActive: Bool
    let statusMessage: String
}

private struct GitHubCodesFile: Decodable {
    let codes: [GitHubCode]
}

private struct GitHubCode: Decodable {
    let no: Int?
    let hash: String
    let active: Bool
    let subscriberName: String?
    let phoneNumber: String?
    let deviceName: String?
    let expiresAt: String
}

@MainActor
final class GitHubSubscriptionManager: ObservableObject {
    static let shared = GitHubSubscriptionManager()

    @Published private(set) var isUnlocked = false
    @Published private(set) var isChecking = false
    @Published private(set) var currentTicket: KiraSubscriptionTicket?
    @Published var errorMessage: String?

    private let ticketKey = "KiraStore.github.subscription.ticket.fixedExpiry.v1"
    private let salt = "KiraStoreSalt2026"
    private let codesURL = URL(string: "https://raw.githubusercontent.com/jacckop/kodex/main/codes.json")!

    private init() {
        currentTicket = readTicket()
        isUnlocked = currentTicket?.isActive == true && Date() < (currentTicket?.expiresAt ?? .distantPast)
    }

    func activate(code: String) async {
        let displayCode = code.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedCode = normalizeCode(code)

        guard !normalizedCode.isEmpty else {
            errorMessage = "اكتب مفتاح التفعيل"
            return
        }

        isChecking = true
        errorMessage = nil

        defer {
            isChecking = false
        }

        do {
            let codeHash = sha256(normalizedCode + "|" + salt)
            let result = try await fetchCodesFile()
            let now = result.serverDate ?? Date()

            guard let matchedCode = result.file.codes.first(where: { $0.hash.lowercased() == codeHash.lowercased() }) else {
                lock(message: "مفتاح التفعيل غير صحيح", keepTicket: true)
                return
            }

            guard matchedCode.active else {
                lock(message: "هذا المفتاح متوقف أو مستخدم", keepTicket: true)
                return
            }

            guard let expiryDate = parseISODate(matchedCode.expiresAt) else {
                lock(message: "تاريخ انتهاء المفتاح غير صحيح", keepTicket: true)
                return
            }

            guard now < expiryDate else {
                lock(message: "انتهت مدة هذا المفتاح", keepTicket: true)
                return
            }

            let ticket = makeTicket(
                code: displayCode,
                codeHash: codeHash,
                githubCode: matchedCode,
                expiresAt: expiryDate,
                now: now,
                activatedAt: now,
                isActive: true,
                statusMessage: "فعال"
            )

            saveTicket(ticket)
            currentTicket = ticket
            isUnlocked = true
            errorMessage = nil
        } catch {
            errorMessage = "فشل الاتصال بملف مفاتيح الاشتراك"
        }
    }

    func recheckCurrentSubscription() async {
        guard let savedTicket = currentTicket ?? readTicket() else {
            isUnlocked = false
            return
        }

        isChecking = true
        errorMessage = nil

        defer {
            isChecking = false
        }

        do {
            let result = try await fetchCodesFile()
            let now = result.serverDate ?? Date()

            guard let matchedCode = result.file.codes.first(where: { $0.hash.lowercased() == savedTicket.codeHash.lowercased() }) else {
                updateSavedTicket(savedTicket, now: now, isActive: false, statusMessage: "المفتاح غير موجود")
                lock(message: "المفتاح غير موجود", keepTicket: true)
                return
            }

            guard let expiryDate = parseISODate(matchedCode.expiresAt) else {
                updateSavedTicket(savedTicket, now: now, isActive: false, statusMessage: "تاريخ الانتهاء غير صحيح")
                lock(message: "تاريخ انتهاء المفتاح غير صحيح", keepTicket: true)
                return
            }

            // مهم:
            // عند إعادة الفحص لا نستخدم active لإقفال المشترك الحالي.
            // active هنا معناها فقط: هل الكود متاح لتفعيل جديد أم لا.
            // بعد ما المستخدم يفعّل الكود، يظل اشتراكه شغال إلى expiresAt
            // حتى لو غيّرت active إلى false في GitHub حتى تمنع استخدام الكود مرة ثانية.

            guard now < expiryDate else {
                let ticket = makeTicket(
                    code: savedTicket.code,
                    codeHash: savedTicket.codeHash,
                    githubCode: matchedCode,
                    expiresAt: expiryDate,
                    now: now,
                    activatedAt: savedTicket.activatedAt,
                    isActive: false,
                    statusMessage: "منتهي"
                )
                saveTicket(ticket)
                currentTicket = ticket
                lock(message: "انتهت مدة الاشتراك، أدخل مفتاح جديد", keepTicket: true)
                return
            }

            let ticket = makeTicket(
                code: savedTicket.code,
                codeHash: savedTicket.codeHash,
                githubCode: matchedCode,
                expiresAt: expiryDate,
                now: now,
                activatedAt: savedTicket.activatedAt,
                isActive: true,
                statusMessage: "فعال"
            )

            saveTicket(ticket)
            currentTicket = ticket
            isUnlocked = true
            errorMessage = nil
        } catch {
            if Date() < savedTicket.expiresAt && savedTicket.isActive {
                currentTicket = savedTicket
                isUnlocked = true
            } else {
                updateSavedTicket(savedTicket, now: Date(), isActive: false, statusMessage: "منتهي")
                lock(message: "انتهت مدة الاشتراك", keepTicket: true)
            }
        }
    }

    func clearError() {
        errorMessage = nil
    }

    func lock(message: String? = nil, keepTicket: Bool = true) {
        isUnlocked = false
        errorMessage = message

        if !keepTicket {
            KeychainHelper.delete(key: ticketKey)
            currentTicket = nil
        }
    }

    private func makeTicket(
        code: String,
        codeHash: String,
        githubCode: GitHubCode,
        expiresAt: Date,
        now: Date,
        activatedAt: Date? = nil,
        isActive: Bool,
        statusMessage: String
    ) -> KiraSubscriptionTicket {
        KiraSubscriptionTicket(
            code: code,
            codeHash: codeHash,
            codeNumber: githubCode.no,
            subscriberName: githubCode.subscriberName ?? "",
            phoneNumber: githubCode.phoneNumber ?? "",
            deviceName: githubCode.deviceName ?? "",
            expiresAt: expiresAt,
            activatedAt: activatedAt ?? now,
            lastCheckedAt: now,
            isActive: isActive,
            statusMessage: statusMessage
        )
    }

    private func updateSavedTicket(
        _ ticket: KiraSubscriptionTicket,
        now: Date,
        isActive: Bool,
        statusMessage: String
    ) {
        let updated = KiraSubscriptionTicket(
            code: ticket.code,
            codeHash: ticket.codeHash,
            codeNumber: ticket.codeNumber,
            subscriberName: ticket.subscriberName,
            phoneNumber: ticket.phoneNumber,
            deviceName: ticket.deviceName,
            expiresAt: ticket.expiresAt,
            activatedAt: ticket.activatedAt,
            lastCheckedAt: now,
            isActive: isActive,
            statusMessage: statusMessage
        )

        saveTicket(updated)
        currentTicket = updated
    }

    private func fetchCodesFile() async throws -> (file: GitHubCodesFile, serverDate: Date?) {
        var components = URLComponents(url: codesURL, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "t", value: String(Int(Date().timeIntervalSince1970)))
        ]

        var request = URLRequest(url: components.url!)
        request.timeoutInterval = 10
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        request.setValue("no-cache", forHTTPHeaderField: "Pragma")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode) else {
            throw NSError(domain: "KiraStore.Subscription", code: 1)
        }

        let serverDate = parseHTTPDate(http.value(forHTTPHeaderField: "Date"))
        let file = try JSONDecoder().decode(GitHubCodesFile.self, from: data)

        return (file, serverDate)
    }

    private func normalizeCode(_ code: String) -> String {
        code
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
            .replacingOccurrences(of: " ", with: "")
    }

    private func sha256(_ value: String) -> String {
        let data = Data(value.utf8)
        let hash = SHA256.hash(data: data)
        return hash.map { String(format: "%02x", $0) }.joined()
    }

    private func parseISODate(_ value: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]

        if let date = formatter.date(from: value) {
            return date
        }

        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: value)
    }

    private func parseHTTPDate(_ value: String?) -> Date? {
        guard let value else {
            return nil
        }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE',' dd MMM yyyy HH':'mm':'ss z"

        return formatter.date(from: value)
    }

    private func saveTicket(_ ticket: KiraSubscriptionTicket) {
        guard let data = try? JSONEncoder().encode(ticket),
              let string = String(data: data, encoding: .utf8) else {
            return
        }

        try? KeychainHelper.save(key: ticketKey, value: string)
    }

    private func readTicket() -> KiraSubscriptionTicket? {
        guard let string = KeychainHelper.read(key: ticketKey),
              let data = string.data(using: .utf8) else {
            return nil
        }

        return try? JSONDecoder().decode(KiraSubscriptionTicket.self, from: data)
    }
}
