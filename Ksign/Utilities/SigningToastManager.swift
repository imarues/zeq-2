//
//  SigningToastManager.swift
//  Ksign
//
//  المسار: Ksign/Utilities/SigningToastManager.swift
//

import SwiftUI

// MAeRK: - نوع التنويه

enum ToastMode {
    case signing(appName: String)    // زر تثبيت — توقيع سحابي
    case downloading(fileName: String) // زر Get — تحميل يدوي
}

// MARK: - Manager

final class SigningToastManager: ObservableObject {
    static let shared = SigningToastManager()

    @Published var isVisible: Bool = false
    @Published var mode: ToastMode = .signing(appName: "")

    private var hideTask: Task<Void, Never>?
    private init() {}

    // ── زر تثبيت (توقيع سحابي) ──
    func show(appName: String) {
        present(mode: .signing(appName: appName))
    }

    // ── زر Get (تحميل يدوي) ──
    func showDownload(fileName: String) {
        // شيل الامتداد من اسم الملف للعرض
        let name = URL(fileURLWithPath: fileName)
            .deletingPathExtension().lastPathComponent
        present(mode: .downloading(fileName: name))
    }

    // ── إخفاء عام ──
    func dismiss() {
        hideTask?.cancel()
        withAnimation(.easeInOut(duration: 0.3)) { isVisible = false }
    }

    // ── إخفاء التحميل فقط (لا يلغي toast التوقيع لو شغّال) ──
    func dismissDownload() {
        if case .downloading = mode { dismiss() }
    }

    // MARK: - Private

    private func present(mode: ToastMode) {
        hideTask?.cancel()
        self.mode = mode
        withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) {
            isVisible = true
        }
        hideTask = Task {
            try? await Task.sleep(nanoseconds: 7_000_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeInOut(duration: 0.35)) { isVisible = false }
            }
        }
    }
}

// MARK: - Toast View

struct SigningBackgroundToast: View {
    @ObservedObject var manager: SigningToastManager
    @State private var countdown: Int = 7
    @State private var timer: Timer?
    @State private var progress: Double = 1.0

    // نص حسب النوع
    private var titleText: String {
        switch manager.mode {
        case .signing:    return "يمكنك مغادرة التطبيق"
        case .downloading: return "يمكنك مغادرة التطبيق"
        }
    }

    private var bodyText: String {
        switch manager.mode {
        case .signing(let appName):
            return "سيتم توقيع \(appName.isEmpty ? "التطبيق" : appName) وإشعارك عند الاكتمال"
        case .downloading(let fileName):
            return "سيستمر تحميل \(fileName.isEmpty ? "الملف" : fileName) وإشعارك عند الاكتمال"
        }
    }

    private var iconName: String {
        switch manager.mode {
        case .signing:    return "arrow.trianglehead.2.clockwise.rotate.90.iphone"
        case .downloading: return "arrow.down.circle.fill"
        }
    }

    var body: some View {
        if manager.isVisible {
            VStack(spacing: 0) {
                Spacer()
                toastCard
                    .padding(.horizontal, 16)
                    .padding(.bottom, 58)
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .onAppear { startCountdown() }
            .onDisappear { stopCountdown() }
        }
    }

    // MARK: - البطاقة

    private var toastCard: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                // أيقونة
                ZStack {
                    Circle()
                        .fill(Color.accentColor.opacity(0.15))
                        .frame(width: 38, height: 38)
                    Image(systemName: iconName)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                }

                // النص
                VStack(alignment: .leading, spacing: 2) {
                    Text(titleText)
                        .font(.subheadline.bold())
                        .foregroundStyle(.primary)
                    Text(bodyText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Spacer()

                // عداد + زر إغلاق
                VStack(spacing: 4) {
                    Button { manager.dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.tertiary)
                    }
                    Text("\(countdown)s")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
            }

            // شريط العد التنازلي
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color(uiColor: .quaternarySystemFill))
                        .frame(height: 3)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.accentColor.opacity(0.6))
                        .frame(width: geo.size.width * progress, height: 3)
                        .animation(.linear(duration: 1.0), value: progress)
                }
            }
            .frame(height: 3)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.15), radius: 16, x: 0, y: -4)
    }

    // MARK: - Countdown

    private func startCountdown() {
        countdown = 7
        progress  = 1.0
        stopCountdown()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            if countdown > 1 {
                countdown -= 1
                progress = Double(countdown) / 7.0
            } else {
                stopCountdown()
            }
        }
    }

    private func stopCountdown() {
        timer?.invalidate()
        timer = nil
    }
}
