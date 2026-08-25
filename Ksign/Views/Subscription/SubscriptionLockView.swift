import SwiftUI
import UIKit

struct SubscriptionLockView: View {
    @ObservedObject var subscription: GitHubSubscriptionManager
    @Binding var activationCode: String
    @Binding var isActivationCardVisible: Bool

    let activateAction: () -> Void

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            if isActivationCardVisible {
                activationCard
                    .transition(.scale.combined(with: .opacity))
            } else {
                collapsedLockCard
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.snappy, value: isActivationCardVisible)
    }

    private var activationCard: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.fill")
                .font(.system(size: 42, weight: .bold))
                .foregroundStyle(.primary)

            VStack(spacing: 6) {
                Text("KiraStore مقفل")
                    .font(.title3.weight(.bold))

                Text("أدخل مفتاح الاشتراك حتى يتم فتح قسم الأبستور والتحميل منه.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            TextField("مفتاح الاشتراك", text: $activationCode)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled(true)
                .keyboardType(.asciiCapable)
                .padding(12)
                .background {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(uiColor: .secondarySystemBackground))
                }

            if let error = subscription.errorMessage, !error.isEmpty {
                Text(error)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }

            HStack(spacing: 10) {
                Button("إلغاء") {
                    activationCode = ""
                    subscription.clearError()
                    isActivationCardVisible = false
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity)

                Button {
                    activateAction()
                } label: {
                    if subscription.isChecking {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                    } else {
                        Text("تفعيل")
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(subscription.isChecking)
            }

            Button {
                if let url = URL(string: "https://t.me/ikira18") { UIApplication.shared.open(url, options: [:]) }
            } label: {
                Label("شراء كود", systemImage: "cart.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
        .padding(22)
        .frame(maxWidth: 360)
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(uiColor: .systemBackground))
                .shadow(color: .black.opacity(0.18), radius: 24, x: 0, y: 12)
        }
        .padding(.horizontal, 22)
    }

    private var collapsedLockCard: some View {
        VStack(spacing: 14) {
            Image(systemName: "lock.fill")
                .font(.system(size: 38, weight: .bold))

            Text("قسم KiraStore مقفل")
                .font(.headline)

            Button("إدخال مفتاح") {
                isActivationCardVisible = true
            }
            .buttonStyle(.borderedProminent)

            Button {
                if let url = URL(string: "https://t.me/ikira18") { UIApplication.shared.open(url, options: [:]) }
            } label: {
                Label("شراء كود", systemImage: "cart.fill")
            }
            .buttonStyle(.bordered)
        }
        .padding(22)
        .frame(maxWidth: 320)
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(uiColor: .systemBackground))
                .shadow(color: .black.opacity(0.18), radius: 24, x: 0, y: 12)
        }
        .padding(.horizontal, 22)
    }
}
