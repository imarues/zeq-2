//
//  DownloadButtonView.swift
//  Feather
//
//  Createيd by samsam on 7/25/25.
//  المسار: Ksign/Views/Sources/Apps/DownloadButtonView.swift
//
import SwiftUI
import Combine
import AltSourceKit
import NimbleViews
import UIKit
import BackgroundTasks

struct DownloadButtonView: View {
	let app: ASRepository.App
	var compact: Bool = false
	@ObservedObject private var downloadManager = DownloadManager.shared
	@State private var downloadProgress: Double = 0
	@State private var cancellable: AnyCancellable?

	// حالة التوقيع السحابي
	@State private var isSigning = false
	@State private var signingStatus = "جاري التوقيع..."
	@State private var signingError: String? = nil
	@State private var showError = false

	// حالة التخصيص
	@State private var showCustomizeSheet = false
	@State private var customAppName: String = ""
	@State private var customBundleId: String = ""
	@State private var overrideBundleId: String? = nil
	@State private var overrideAppName: String? = nil

	// مهمة الخلفية
	@State private var bgTaskID: UIBackgroundTaskIdentifier = .invalid

	// ✅ بوب خيارات التحميل
	@State private var showDownloadOptions = false

	// ✅ Toast Manager المحقون من FeatherApp
	@EnvironmentObject private var signingToast: SigningToastManager

	var body: some View {
		ZStack {
			// ── حالة التحميل العادي — نسبة مئوية بسيطة (التفاصيل في الشريط السفلي) ──
			if let currentDownload = downloadManager.getDownload(by: "FeatherManualDownload_\(app.currentUniqueId)") ?? downloadManager.getDownload(by: app.currentUniqueId) {
				Button {
					if currentDownload.isPaused {
						downloadManager.resumeDownload(currentDownload)
					} else {
						downloadManager.pauseDownload(currentDownload)
					}
				} label: {
					ZStack {
						// خلفية
						Circle()
							.fill(Color.accentColor.opacity(0.1))
							.frame(width: 44, height: 44)
						// دائرة التقدم
						Circle()
							.trim(from: 0, to: downloadProgress)
							.stroke(Color.accentColor, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
							.rotationEffect(.degrees(-90))
							.frame(width: 38, height: 38)
							.animation(.easeInOut(duration: 0.24), value: downloadProgress)
						// أيقونة الحالة: اكتمل / pause / play / نسبة
						if downloadProgress >= 0.95 {
							Image(systemName: "archivebox.fill")
								.font(.system(size: 13, weight: .bold))
								.foregroundStyle(Color.accentColor)
						} else if currentDownload.isPaused {
							Image(systemName: "play.fill")
								.font(.system(size: 12, weight: .bold))
								.foregroundStyle(Color.orange)
						} else {
							Text("\(Int(downloadProgress * 100))")
								.font(.system(size: 11, weight: .bold).monospacedDigit())
								.foregroundStyle(Color.accentColor)
								.contentTransition(.numericText())
						}
					}
				}
				.buttonStyle(.plain)
				.compatTransition()

			// ── عداد التوقيع السحابي ──
			} else if isSigning {
				HStack(spacing: 5) {
					ProgressView()
						.scaleEffect(0.75)
					Text(signingStatus)
						.font(.caption2.bold())
						.foregroundStyle(.secondary)
						.lineLimit(1)
						.frame(maxWidth: compact ? 132 : 90)
				}
				.padding(.horizontal, 10)
				.padding(.vertical, 6)
				.background(Color(uiColor: .quaternarySystemFill))
				.clipShape(Capsule())
				.compatTransition()

			// ── الأزرار ──
			} else {
				HStack(spacing: compact ? 8 : 6) {

					// ✅ زر Get — يعرض بوب الخيارات
					Button {
						showDownloadOptions = true
					} label: {
						Text(.localized("Get"))
							.lineLimit(1)
							.minimumScaleFactor(0.82)
							.font(compact ? .subheadline.bold() : .headline.bold())
							.foregroundStyle(Color.accentColor)
							.frame(width: compact ? 76 : nil, height: compact ? 34 : nil)
							.padding(.horizontal, compact ? 0 : 18)
							.padding(.vertical, compact ? 0 : 6)
							.background(Color(uiColor: .quaternarySystemFill))
							.clipShape(Capsule())
							.contentShape(Capsule())
					}
					.buttonStyle(.plain)
					.compatTransition()
					// ✅ البوب
					.confirmationDialog("اختر طريقة التحميل", isPresented: $showDownloadOptions, titleVisibility: .visible) {
						// الخيار الأول: تحميل فقط
						Button("تحميل الملف فقط") {
							_startDownload(intent: .downloadOnly)
						}
						// الخيار الثاني: تحميل + فتح التوقيع
						Button("تحميل وتوقيع") {
							_startDownload(intent: .downloadAndSign)
						}
						// الخيار الثالث: تحميل + تثبيت تلقائي
						Button("تحميل وتثبيت مباشرة") {
							_startDownload(intent: .downloadAndInstall)
						}
						Button("إلغاء", role: .cancel) {}
					} message: {
						Text("سيبدأ التحميل ثم ينفذ الإجراء المختار تلقائياً")
					}

					// زر تثبيت سحابي
					Button {
						startCloudInstall()
					} label: {
						Text("تثبيت")
							.lineLimit(1)
							.minimumScaleFactor(0.82)
							.font(compact ? .subheadline.bold() : .headline.bold())
							.foregroundStyle(.white)
							.frame(width: compact ? 70 : nil, height: compact ? 34 : nil)
							.padding(.horizontal, compact ? 0 : 14)
							.padding(.vertical, compact ? 0 : 6)
							.background(Color.accentColor)
							.clipShape(Capsule())
							.contentShape(Capsule())
					}
					.buttonStyle(.plain)
					.contextMenu {
						// ── تكرار ──
						Menu {
							ForEach(1...5, id: \.self) { index in
								Button {
									let base = app.id ?? "com.app.id"
									overrideBundleId = "\(base)\(index)"
									overrideAppName = nil
									startCloudInstall()
								} label: {
									Label(cloneLabel(index), systemImage: "doc.on.doc")
								}
							}
						} label: {
							Label("تكرار", systemImage: "doc.on.doc.fill")
						}

						// ── تخصيص ──
						Button {
							customAppName  = app.name ?? ""
							customBundleId = app.id ?? ""
							showCustomizeSheet = true
						} label: {
							Label("تخصيص", systemImage: "slider.horizontal.3")
						}
					}
					.compatTransition()
				}
			}
		}
		.sheet(isPresented: $showCustomizeSheet) {
			CustomizeInstallSheet(
				appName: $customAppName,
				bundleId: $customBundleId
			) {
				overrideAppName  = customAppName.isEmpty  ? nil : customAppName
				overrideBundleId = customBundleId.isEmpty ? nil : customBundleId
				showCustomizeSheet = false
				DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
					startCloudInstall()
				}
			}
		}
		.alert("فشل التثبيت", isPresented: $showError) {
			Button("حسناً", role: .cancel) {}
		} message: {
			Text(signingError ?? "خطأ غير معروف")
		}
		.onAppear(perform: setupObserver)
		.onDisappear { cancellable?.cancel() }
		.onChange(of: downloadManager.downloads.description) { _ in
			setupObserver()
		}
	}

	// MARK: - Download with Intent

	/// يبدأ التحميل بالـ intent الذي اختاره المستخدم من البوب
	private func _startDownload(intent: DownloadIntent) {
		guard let url = app.currentDownloadUrl else { return }
		_ = downloadManager.startDownload(
			from: url,
			id: "FeatherManualDownload_\(app.currentUniqueId)",
			intent: intent
		)
	}

	// MARK: - Cloud Install

	private func startCloudInstall() {
		guard let ipaURL = app.currentDownloadUrl?.absoluteString else { return }

		isSigning = true
		signingStatus = "جاري الإرسال..."

		let bundleId    = overrideBundleId
		let appName     = overrideAppName
		let displayName = app.name ?? "التطبيق"
		overrideBundleId = nil
		overrideAppName  = nil

		// طلب إذن الإشعارات لو لم يُطلب بعد
		CocoCloudService.requestNotificationPermission()

		// ✅ أظهر التنويه للمستخدم — يمكنك مغادرة التطبيق
		signingToast.show(appName: displayName)

		// ابدأ Background Task
		bgTaskID = UIApplication.shared.beginBackgroundTask(withName: "CocoCloudSigning") {
			endBackgroundTask()
		}

		// ✅ ابدأ الجزيرة التفاعلية لعملية التثبيت السحابي (coco)
		let liveActivityId = "CocoCloudInstall_\(app.currentUniqueId)"
		if #available(iOS 16.2, *) {
			LiveActivityManager.shared.start(
				id: liveActivityId,
				appName: displayName,
				kind: .cloudInstall,
				stage: .preparing,
				progress: 0.05
			)
		}

		CocoCloudService.shared.signWithUserCert(
			ipaURL: ipaURL,
			bundleIdOverride: bundleId,
			appNameOverride: appName,
			appDisplayName: displayName,
			onProgress: { status in
				DispatchQueue.main.async {
					signingStatus = status
					// ✅ حدّث الجزيرة التفاعلية حسب مرحلة النص القادم من الخدمة
					// (coco لا يرسل نسبة حقيقية، فنقدّر تقدّماً مرحلياً منطقياً)
					if #available(iOS 16.2, *) {
						let (stage, progress) = Self._cocoStage(for: status)
						LiveActivityManager.shared.update(
							id: liveActivityId,
							stage: stage,
							progress: progress,
							detailText: status
						)
					}
				}
			},
			completion: { result in
				DispatchQueue.main.async {
					endBackgroundTask()
					// ✅ أخفِ التنويه عند اكتمال العملية (نجاح أو فشل)
					signingToast.dismiss()
					isSigning = false

					switch result {
					case .success(let itmsURL):
						if #available(iOS 16.2, *) {
							LiveActivityManager.shared.end(id: liveActivityId, stage: .completed)
						}
						if let url = URL(string: itmsURL) {
							UIApplication.shared.open(url)
						}
					case .failure(let error):
						signingError = error.localizedDescription
						showError = true
						if #available(iOS 16.2, *) {
							LiveActivityManager.shared.end(
								id: liveActivityId,
								stage: .failed,
								detailText: error.localizedDescription
							)
						}
					}
				}
			}
		)
	}

	/// يحوّل نص حالة coco (عربي) إلى مرحلة ونسبة تقريبية لعرضها بالجزيرة التفاعلية
	private static func _cocoStage(for status: String) -> (KsignActivityStage, Double) {
		if status.contains("إرسال") {
			return (.preparing, 0.15)
		} else if status.contains("توقيع") {
			return (.signing, 0.55)
		} else if status.contains("تثبيت") {
			return (.installing, 0.85)
		} else if status.contains("اكتمل") {
			return (.completed, 1.0)
		}
		return (.preparing, 0.1)
	}

	// MARK: - Background Task Helper

	private func endBackgroundTask() {
		guard bgTaskID != .invalid else { return }
		UIApplication.shared.endBackgroundTask(bgTaskID)
		bgTaskID = .invalid
	}

	// MARK: - Helpers

	private func cloneLabel(_ n: Int) -> String {
		switch n {
		case 1: return "نسخة الأولى"
		case 2: return "نسخة الثانية"
		case 3: return "نسخة الثالثة"
		case 4: return "نسخة الرابعة"
		case 5: return "نسخة الخامسة"
		default: return "نسخة \(n)"
		}
	}

	// MARK: - Progress Observer

	private func setupObserver() {
		cancellable?.cancel()
		guard let download = downloadManager.getDownload(by: "FeatherManualDownload_\(app.currentUniqueId)") ?? downloadManager.getDownload(by: app.currentUniqueId) else {
			downloadProgress = 0
			return
		}
		downloadProgress = download.overallProgress
		let publisher = Publishers.CombineLatest(
			download.$progress,
			download.$unpackageProgress
		)
		cancellable = publisher.sink { _, _ in
			downloadProgress = download.overallProgress
		}
	}
}

// MARK: - نافذة التخصيص

struct CustomizeInstallSheet: View {
	@Binding var appName: String
	@Binding var bundleId: String
	let onInstall: () -> Void
	@Environment(\.dismiss) private var dismiss

	var body: some View {
		NavigationView {
			List {
				Section(header: Text("اسم التطبيق")) {
					TextField("اسم التطبيق", text: $appName)
						.autocorrectionDisabled()
						.textInputAutocapitalization(.never)
				}
				Section(header: Text("Bundle ID")) {
					TextField("com.example.app", text: $bundleId)
						.autocorrectionDisabled()
						.textInputAutocapitalization(.never)
						.font(.system(.body, design: .monospaced))
				}
				Section {
					Button {
						onInstall()
					} label: {
						HStack {
							Spacer()
							Text("تثبيت الآن")
								.font(.headline.bold())
								.foregroundStyle(.white)
							Spacer()
						}
						.padding(.vertical, 6)
						.background(Color.accentColor)
						.clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
					}
					.listRowBackground(Color.clear)
					.buttonStyle(.plain)
				}
			}
			.navigationTitle("تخصيص التثبيت")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button("إلغاء") { dismiss() }
				}
			}
		}
	}
}
