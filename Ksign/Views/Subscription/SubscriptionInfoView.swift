import SwiftUI
import UIKit

struct SubscriptionInfoView: View {
    @StateObject private var subscription = GitHubSubscriptionManager.shared

    var body: some View {
        Form {
            if let ticket = subscription.currentTicket {
                Section("حالة الاشتراك") {
                    infoRow(title: "الحالة", value: subscription.isUnlocked ? "فعال" : ticket.statusMessage)
                    infoRow(title: "رقم الكود", value: ticket.codeNumber.map { String($0) } ?? "غير محدد")
                    infoRow(title: "الكود", value: ticket.code.isEmpty ? "غير محدد" : ticket.code)
                    infoRow(title: "تاريخ الانتهاء", value: formatDate(ticket.expiresAt))
                    infoRow(title: "آخر فحص", value: formatDate(ticket.lastCheckedAt))
                }

                Section("معلومات المستخدم") {
                    infoRow(title: "اسم المشترك", value: cleaned(ticket.subscriberName))
                    infoRow(title: "رقم الموبايل", value: cleaned(ticket.phoneNumber))
                    infoRow(title: "اسم الجهاز", value: cleaned(ticket.deviceName))
                }

                Section {
                    Button {
                        Task {
                            await subscription.recheckCurrentSubscription()
                        }
                    } label: {
                        if subscription.isChecking {
                            HStack {
                                ProgressView()
                                Text("جاري الفحص...")
                            }
                        } else {
                            Label("تحديث معلومات الاشتراك", systemImage: "arrow.clockwise")
                        }
                    }

                    Button {
                        if let url = URL(string: "https://t.me/ikira18") { UIApplication.shared.open(url, options: [:]) }
                    } label: {
                        Label("شراء كود جديد", systemImage: "cart.fill")
                    }
                }
            } else {
                Section {
                    VStack(spacing: 12) {
                        Image(systemName: "key.slash")
                            .font(.system(size: 42))
                            .foregroundStyle(.secondary)

                        Text("لا توجد معلومات اشتراك")
                            .font(.headline)

                        Text("بعد إدخال كود صحيح داخل قسم KiraStore ستظهر هنا معلومات المشترك والجهاز وتاريخ الانتهاء.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                }

                Section {
                    Button {
                        if let url = URL(string: "https://t.me/ikira18") { UIApplication.shared.open(url, options: [:]) }
                    } label: {
                        Label("شراء كود", systemImage: "cart.fill")
                    }
                }
            }
        }
        .navigationTitle("معلومات الاشتراك")
        .task {
            await subscription.recheckCurrentSubscription()
        }
    }

    private func infoRow(title: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .foregroundStyle(.secondary)

            Spacer(minLength: 12)

            Text(value)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
    }

    private func cleaned(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "غير محدد" : trimmed
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ar")
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
