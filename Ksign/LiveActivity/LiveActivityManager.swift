//
//  LiveActivityManager.swift
//  Ksign
//
//  ⚠️ Target Membership: تطبيق Ksign فقط (App Target) — لا تضِفه لهدف الودجت.
//
//  مسؤول عن التحكّم بالجزيرة التفاعلية (Dynamic Island) وشاشة القفل (Live Activity)
//  لعمليتين:
//   1) التحميل العادي (DownloadManager)
//   2) التثبيت السحابي عبر Coco (DownloadButtonView.startCloudInstall)
//
//  يعمل بأمان على الأجهزة/الإصدارات غير الداعمة (لا تحدث أي شيء إن لم تتوفر
//  ActivityKit أو لم يفعّل المستخدم "Live Activities" من الإعدادات).
//

import Foundation

#if canImport(ActivityKit)
import ActivityKit

@available(iOS 16.1, *)
final class LiveActivityManager {

	static let shared = LiveActivityManager()
	private init() {}

	// نحتفظ بمرجع الـ Activity لكل معرّف عملية (download.id أو معرّف التثبيت)
	private var activities: [String: Activity<KsignActivityAttributes>] = [:]

	/// هل الجهاز/النظام يدعم الجزيرة التفاعلية والمستخدم مفعّلها؟
	var isSupported: Bool {
		ActivityAuthorizationInfo().areActivitiesEnabled
	}

	// MARK: - بدء نشاط جديد

	@discardableResult
	func start(
		id: String,
		appName: String,
		kind: KsignActivityKind,
		stage: KsignActivityStage,
		progress: Double = 0,
		detailText: String? = nil
	) -> Activity<KsignActivityAttributes>? {
		guard isSupported else { return nil }

		// لو فيه نشاط سابق بنفس المعرف، حدّثه بدل ما تسوي نشاط مكرر
		if let existing = activities[id] {
			update(id: id, stage: stage, progress: progress, detailText: detailText)
			return existing
		}

		let attributes = KsignActivityAttributes(appName: appName, kind: kind)
		let state = KsignActivityAttributes.ContentState(
			progress: progress,
			stage: stage,
			detailText: detailText
		)

		do {
			let activity = try Activity.request(
				attributes: attributes,
				content: .init(state: state, staleDate: nil),
				pushType: nil
			)
			activities[id] = activity
			return activity
		} catch {
			print("⚠️ LiveActivityManager: فشل بدء الجزيرة التفاعلية: \(error.localizedDescription)")
			return nil
		}
	}

	// MARK: - تحديث نشاط قائم

	func update(
		id: String,
		stage: KsignActivityStage,
		progress: Double,
		detailText: String? = nil
	) {
		guard let activity = activities[id] else { return }
		let state = KsignActivityAttributes.ContentState(
			progress: min(max(progress, 0), 1),
			stage: stage,
			detailText: detailText
		)
		Task {
			await activity.update(.init(state: state, staleDate: nil))
		}
	}

	// MARK: - إنهاء نشاط (نجاح أو فشل)

	func end(
		id: String,
		stage: KsignActivityStage = .completed,
		detailText: String? = nil,
		dismissAfter seconds: TimeInterval = 3
	) {
		guard let activity = activities[id] else { return }
		let finalState = KsignActivityAttributes.ContentState(
			progress: 1.0,
			stage: stage,
			detailText: detailText
		)
		Task {
			await activity.update(.init(state: finalState, staleDate: nil))
			try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
			await activity.end(.init(state: finalState, staleDate: nil), dismissalPolicy: .immediate)
			activities.removeValue(forKey: id)
		}
	}

	/// إنهاء فوري بدون انتظار (مثلاً عند الإلغاء)
	func cancel(id: String) {
		guard let activity = activities[id] else { return }
		Task {
			await activity.end(nil, dismissalPolicy: .immediate)
			activities.removeValue(forKey: id)
		}
	}
}

#else

/// نسخة بديلة فارغة (no-op) لو ActivityKit غير متاح — حتى يبقى الكود يترجم بدون أخطاء.
final class LiveActivityManager {
	static let shared = LiveActivityManager()
	private init() {}
	var isSupported: Bool { false }
	func start(id: String, appName: String, kind: Any, stage: Any, progress: Double = 0, detailText: String? = nil) {}
	func update(id: String, stage: Any, progress: Double, detailText: String? = nil) {}
	func end(id: String, stage: Any? = nil, detailText: String? = nil, dismissAfter seconds: TimeInterval = 3) {}
	func cancel(id: String) {}
}

#endif
