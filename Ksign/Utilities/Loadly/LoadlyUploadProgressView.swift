//
//  LoadlyUploadProgressView.swift
//  Ksign
//

import SwiftUI

struct LoadlyUploadProgressView: View {
    @ObservedObject var uploader: LoadlyUploadManager

    private var percentText: String {
        "\(Int((uploader.progress * 100).rounded()))%"
    }

    private var byteText: String {
        guard uploader.totalBytes > 0 else { return "جاري حساب الحجم..." }
        let sent = ByteCountFormatter.string(fromByteCount: uploader.uploadedBytes, countStyle: .file)
        let total = ByteCountFormatter.string(fromByteCount: uploader.totalBytes, countStyle: .file)
        return "\(sent) / \(total)"
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(systemName: "icloud.and.arrow.up.fill")
                    .font(.system(size: 54, weight: .semibold))
                    .foregroundStyle(.tint)

                VStack(spacing: 8) {
                    Text("رفع التطبيق")
                        .font(.title3.bold())
                    Text(uploader.statusMessage)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                VStack(spacing: 10) {
                    ProgressView(value: uploader.progress)
                        .progressViewStyle(.linear)
                    HStack {
                        Text(percentText)
                            .font(.headline.monospacedDigit())
                        Spacer()
                        Text(byteText)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal)

                Button(role: .cancel) {
                    Task { @MainActor in
                        uploader.cancel()
                    }
                } label: {
                    Text("إلغاء الرفع")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .padding(.horizontal)
            }
            .padding(24)
            .navigationTitle("Loadly")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
