//
//  DownloadHeaderView.swift
//  Feather
//
//  المسار: Ksign/Views/Download/DownloadHeaderView.swift
//

import SwiftUI
import Combine

// MARK: - DownloadHeaderView

struct DownloadHeaderView: View {
    @ObservedObject var downloadManager: DownloadManager
    @ObservedObject var toastManager: SigningToastManager = .shared
    @State private var isMinimized: Bool = false

    var body: some View {
        GeometryReader { geo in
            let bottomInset = geo.safeAreaInsets.bottom  // home indicator
            let tabBarHeight: CGFloat = 49
            // ── المسافة من أسفل الشاشة حتى فوق التابار + مسافة تنفس ──
            let aboveTabBar = bottomInset + tabBarHeight + 10

            ZStack(alignment: .bottom) {
                if !downloadManager.manualDownloads.isEmpty {
                    if isMinimized {
                        FloatingDownloadBubble(
                            downloadManager: downloadManager,
                            isMinimized: $isMinimized,
                            safeBottom: aboveTabBar
                        )
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                    } else {
                        unifiedCard
                            .padding(.horizontal, 12)
                            .padding(.bottom, aboveTabBar)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .animation(.spring(response: 0.38, dampingFraction: 0.82),
                       value: downloadManager.manualDownloads.count)
            .animation(.spring(response: 0.35, dampingFraction: 0.78), value: isMinimized)
        }
        .ignoresSafeArea()
    }

    // MARK: - البطاقة الكاملة

    @ViewBuilder
    private var unifiedCard: some View {
        VStack(spacing: 0) {
            if toastManager.isVisible, case .downloading = toastManager.mode {
                DownloadToastBanner(manager: toastManager)
                    .transition(.move(edge: .top).combined(with: .opacity))
                Divider().padding(.horizontal, -14)
            }

            VStack(spacing: 0) {
                if let first = downloadManager.manualDownloads.first {
                    ActiveDownloadRow(download: first, isCompact: false, isMinimized: $isMinimized)
                }
                ForEach(downloadManager.manualDownloads.dropFirst()) { dl in
                    Divider().padding(.horizontal, -14)
                    ActiveDownloadRow(download: dl, isCompact: true, isMinimized: $isMinimized)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.18), radius: 16, x: 0, y: -2)
    }
}

// MARK: - الدائرة العائمة

struct FloatingDownloadBubble: View {
    @ObservedObject var downloadManager: DownloadManager
    @Binding var isMinimized: Bool
    let safeBottom: CGFloat

    // الموضع الفعلي على الشاشة (مركز الدائرة)
    @State private var pos: CGSize = .zero
    @State private var isDragging = false
    @State private var didInit = false

    private let size: CGFloat = 62

    private var firstDownload: Download? { downloadManager.manualDownloads.first }

    // ── تابع overallProgress مباشرة من download.$progress و $unpackageProgress ──
    private var overallProgress: Double {
        guard let dl = firstDownload else { return 0 }
        return dl.overallProgress
    }

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let half = size / 2
            // حدود الحركة
            let minX = half + 8
            let maxX = W - half - 8
            let minY = half + 8
            let maxY = H - safeBottom - half - 8

            ZStack {
                bubbleView
                    // الموضع الحالي
                    .position(
                        x: pos.width.clamped(minX, maxX),
                        y: pos.height.clamped(minY, maxY)
                    )
                    // ── سحب واقعي: نتتبع الإزاحة من موضع البداية ──
                    .gesture(
                        DragGesture(minimumDistance: 2, coordinateSpace: .global)
                            .onChanged { v in
                                isDragging = true
                                // نحسب الموضع الجديد = موضع البداية + الإزاحة الكلية
                                let newX = (v.startLocation.x + v.translation.width).clamped(minX, maxX)
                                let newY = (v.startLocation.y + v.translation.height).clamped(minY, maxY)
                                pos = CGSize(width: newX, height: newY)
                            }
                            .onEnded { v in
                                isDragging = false
                                // التصاق بأقرب جانب أفقي
                                let finalX = pos.width < W / 2 ? minX + 4 : maxX - 4
                                withAnimation(.spring(response: 0.4, dampingFraction: 0.72)) {
                                    pos.width = finalX
                                }
                            }
                    )
                    .onTapGesture {
                        isMinimized = false
                    }
                    .onAppear {
                        guard !didInit else { return }
                        didInit = true
                        // موضع ابتدائي: يمين الشاشة
                        pos = CGSize(width: W - half - 12, height: H - safeBottom - half - 12)
                    }
            }
            .frame(width: W, height: H)
        }
    }

    // ── شكل الدائرة ──
    private var bubbleView: some View {
        ZStack {
            // خلفية زجاجية
            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: size, height: size)
                .shadow(color: .black.opacity(isDragging ? 0.35 : 0.2),
                        radius: isDragging ? 14 : 8, x: 0, y: isDragging ? 6 : 3)

            // حلقة خلفية
            Circle()
                .stroke(Color.primary.opacity(0.08), lineWidth: 3.5)
                .frame(width: size - 10, height: size - 10)

            // حلقة التقدم — تتحدث مع كل تغيير في overallProgress
            Circle()
                .trim(from: 0, to: overallProgress)
                .stroke(
                    Color.accentColor,
                    style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: size - 10, height: size - 10)
                .animation(.linear(duration: 0.4), value: overallProgress)

            // النسبة المئوية
            if let dl = firstDownload, dl.isPaused {
                Image(systemName: "pause.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.orange)
            } else {
                Text("\(Int(overallProgress * 100))%")
                    .font(.system(size: 11, weight: .bold).monospacedDigit())
                    .foregroundStyle(Color.accentColor)
                    .contentTransition(.numericText())
            }
        }
        .scaleEffect(isDragging ? 1.08 : 1.0)
        .animation(.spring(response: 0.25, dampingFraction: 0.6), value: isDragging)
    }
}

// MARK: - تنويه 7 ثواني

struct DownloadToastBanner: View {
    @ObservedObject var manager: SigningToastManager
    @State private var countdown: Int = 7
    @State private var barProgress: Double = 1.0
    @State private var timer: Timer?

    private var fileName: String {
        if case .downloading(let name) = manager.mode { return name }
        return "الملف"
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.accentColor)

            VStack(alignment: .leading, spacing: 2) {
                Text("يمكنك مغادرة التطبيق")
                    .font(.caption.bold())
                    .foregroundStyle(.primary)
                Text("سيستمر تحميل \(fileName) وإشعارك عند الاكتمال")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color(uiColor: .quaternarySystemFill))
                            .frame(height: 2)
                        Capsule()
                            .fill(Color.accentColor.opacity(0.5))
                            .frame(width: geo.size.width * barProgress, height: 2)
                            .animation(.linear(duration: 1.0), value: barProgress)
                    }
                }
                .frame(height: 2)
                .padding(.top, 3)
            }

            Spacer()

            VStack(spacing: 2) {
                Button { manager.dismiss() } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                Text("\(countdown)s")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .onAppear { startCountdown() }
        .onDisappear { stopTimer() }
    }

    private func startCountdown() {
        countdown = 7; barProgress = 1.0
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            guard countdown > 1 else { stopTimer(); return }
            countdown -= 1
            barProgress = Double(countdown) / 7.0
        }
    }
    private func stopTimer() { timer?.invalidate(); timer = nil }
}

// MARK: - ActiveDownloadRow

struct ActiveDownloadRow: View {
    @ObservedObject var download: Download
    let isCompact: Bool
    @Binding var isMinimized: Bool

    private var overallProgress: Double {
        download.onlyArchiving
            ? download.unpackageProgress
            : (0.3 * download.unpackageProgress) + (0.7 * download.progress)
    }

    private var statusText: String {
        if download.isPausePending { return "جاري الإيقاف..." }
        if download.isPaused { return "متوقف مؤقتاً ⏸" }
        if download.unpackageProgress > 0 {
            return "جاري الفك... \(Int(download.unpackageProgress * 100))%"
        }
        if download.totalBytes > 0 {
            return "\(format(download.bytesDownloaded)) / \(format(download.totalBytes))"
        }
        return "جاري الاتصال..."
    }

    var body: some View {
        if isCompact { compactRow } else { fullRow }
    }

    private var fullRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            // ── اسم الملف والنسبة ──
            HStack {
                Image(systemName: download.isPaused
                      ? "pause.circle.fill"
                      : download.unpackageProgress > 0 ? "archivebox.fill" : "arrow.down.circle.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(download.isPaused ? .orange : Color.accentColor)
                    .animation(.easeInOut(duration: 0.2), value: download.isPaused)

                Text(download.fileName)
                    .font(.subheadline.bold())
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer()

                Text("\(Int(overallProgress * 100))%")
                    .font(.subheadline.bold().monospacedDigit())
                    .foregroundStyle(download.isPaused ? .orange : Color.accentColor)
                    .contentTransition(.numericText())
            }

            // ── شريط التقدم ──
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(uiColor: .quaternarySystemFill))
                        .frame(height: 6)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(download.isPaused
                              ? LinearGradient(colors: [.orange, .orange.opacity(0.6)],
                                               startPoint: .leading, endPoint: .trailing)
                              : LinearGradient(colors: [Color.accentColor, Color.accentColor.opacity(0.7)],
                                               startPoint: .leading, endPoint: .trailing))
                        .frame(width: geo.size.width * overallProgress, height: 6)
                        .animation(.easeInOut(duration: 0.3), value: overallProgress)
                }
            }
            .frame(height: 6)

            // ── أزرار التحكم ──
            HStack(spacing: 8) {
                Text(statusText)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)

                Spacer()

                // ── زر الإخفاء — شكل pill واضح ──
                Button {
                    isMinimized = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.down.right.and.arrow.up.left")
                            .font(.system(size: 9, weight: .semibold))
                        Text("إخفاء")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color(uiColor: .quaternarySystemFill))
                    .clipShape(Capsule())
                }
                .buttonStyle(.borderless)

                // ── زر إيقاف مؤقت / استئناف ──
                Button {
                    if download.isPaused {
                        DownloadManager.shared.resumeDownload(download)
                    } else {
                        DownloadManager.shared.pauseDownload(download)
                    }
                } label: {
                    ZStack {
                        Circle()
                            .fill(download.isPaused
                                  ? Color.accentColor.opacity(0.15)
                                  : Color(uiColor: .quaternarySystemFill))
                            .frame(width: 32, height: 32)
                        Image(systemName: download.isPausePending ? "hourglass" : (download.isPaused ? "play.fill" : "pause.fill"))
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(download.isPaused ? Color.accentColor : .secondary)
                    }
                }
                .buttonStyle(.borderless)
                .disabled(download.isPausePending || download.unpackageProgress > 0)
                .opacity((download.isPausePending || download.unpackageProgress > 0) ? 0.55 : 1)
                .animation(.easeInOut(duration: 0.2), value: download.isPaused)
                .animation(.easeInOut(duration: 0.2), value: download.isPausePending)

                // ── زر إلغاء ──
                Button {
                    DownloadManager.shared.cancelDownload(download)
                } label: {
                    ZStack {
                        Circle()
                            .fill(Color.red.opacity(0.1))
                            .frame(width: 32, height: 32)
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.red.opacity(0.8))
                    }
                }
                .buttonStyle(.borderless)
            }
        }
    }

    private var compactRow: some View {
        HStack(spacing: 8) {
            Image(systemName: download.isPaused ? "pause.circle" : "arrow.down.circle")
                .font(.caption.bold())
                .foregroundStyle(download.isPaused ? .orange : .secondary)

            Text(download.fileName)
                .font(.caption)
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(.secondary)

            Spacer()

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color(uiColor: .quaternarySystemFill))
                        .frame(height: 3)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(download.isPaused ? Color.orange.opacity(0.6) : Color.accentColor.opacity(0.6))
                        .frame(width: geo.size.width * overallProgress, height: 3)
                        .animation(.easeInOut(duration: 0.3), value: overallProgress)
                }
            }
            .frame(width: 60, height: 3)

            Text("\(Int(overallProgress * 100))%")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 30, alignment: .trailing)

            Button {
                if download.isPaused {
                    DownloadManager.shared.resumeDownload(download)
                } else {
                    DownloadManager.shared.pauseDownload(download)
                }
            } label: {
                Image(systemName: download.isPausePending ? "hourglass" : (download.isPaused ? "play.fill" : "pause.fill"))
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .disabled(download.isPausePending || download.unpackageProgress > 0)
            .opacity((download.isPausePending || download.unpackageProgress > 0) ? 0.55 : 1)

            Button {
                DownloadManager.shared.cancelDownload(download)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.red.opacity(0.7))
            }
            .buttonStyle(.borderless)
        }
    }

    private func format(_ bytes: Int64) -> String {
        let f = ByteCountFormatter()
        f.allowedUnits = [.useAll]
        f.countStyle = .file
        return f.string(fromByteCount: bytes)
    }
}

// MARK: - Double clamp helper

extension Comparable {
    func clamped(_ lo: Self, _ hi: Self) -> Self {
        min(max(self, lo), hi)
    }
}
