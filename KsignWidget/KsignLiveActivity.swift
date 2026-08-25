//
//  KsignLiveActivity.swift
//  KsignWidgetExtension
//
//  ⚠️ هذا الملف يوضع داخل هدف "الودجت إكستنشن" (Widget Extension Target) فقط.
//  يعرض واجهة الجزيرة التفاعلية (Dynamic Island) وشاشة القفل (Lock Screen)
//  لعمليتي: التحميل، والتثبيت السحابي عبر Coco.
//

import ActivityKit
import WidgetKit
import SwiftUI

@available(iOS 16.1, *)
struct KsignLiveActivity: Widget {
	var body: some WidgetConfiguration {
		ActivityConfiguration(for: KsignActivityAttributes.self) { context in
			// MARK: - بطاقة شاشة القفل / Notification Center
			LockScreenLiveActivityView(context: context)
				.activityBackgroundTint(Color.black.opacity(0.85))
				.activitySystemActionForegroundColor(.white)

		} dynamicIsland: { context in
			DynamicIsland {
				// MARK: - الشكل الموسّع (Expanded) عند الضغط المطوّل على الجزيرة
				DynamicIslandExpandedRegion(.leading) {
					Image(systemName: context.state.stage.systemImage)
						.font(.title2)
						.foregroundStyle(.white)
						.padding(.leading, 4)
				}
				DynamicIslandExpandedRegion(.trailing) {
					Text("\(Int(context.state.progress * 100))%")
						.font(.title3.bold())
						.foregroundStyle(.white)
						.monospacedDigit()
				}
				DynamicIslandExpandedRegion(.bottom) {
					VStack(alignment: .leading, spacing: 6) {
						Text(context.attributes.appName)
							.font(.subheadline.bold())
							.foregroundStyle(.white)
							.lineLimit(1)
						ProgressView(value: context.state.progress)
							.tint(.accentColor)
						Text(context.state.detailText ?? context.state.stage.localizedTitle)
							.font(.caption2)
							.foregroundStyle(.white.opacity(0.7))
							.lineLimit(1)
					}
					.padding(.horizontal, 4)
				}
			} compactLeading: {
				// المنطقة الصغيرة اليسرى بجانب الكاميرا
				Image(systemName: context.state.stage.systemImage)
					.foregroundStyle(.white)
			} compactTrailing: {
				// المنطقة الصغيرة اليمنى — نسبة مئوية مصغّرة كدائرة تقدّم
				ZStack {
					Circle()
						.stroke(Color.white.opacity(0.25), lineWidth: 3)
					Circle()
						.trim(from: 0, to: max(context.state.progress, 0.02))
						.stroke(Color.accentColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
						.rotationEffect(.degrees(-90))
					Text("\(Int(context.state.progress * 100))")
						.font(.system(size: 9, weight: .bold))
						.foregroundStyle(.white)
				}
				.frame(width: 20, height: 20)
			} minimal: {
				// الشكل الأدنى عند وجود عدّة أنشطة بنفس الوقت
				ZStack {
					Circle()
						.stroke(Color.white.opacity(0.25), lineWidth: 3)
					Circle()
						.trim(from: 0, to: max(context.state.progress, 0.02))
						.stroke(Color.accentColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
						.rotationEffect(.degrees(-90))
				}
			}
			.widgetURL(URL(string: "ksign://liveactivity"))
			.keylineTint(Color.accentColor)
		}
	}
}

// MARK: - بطاقة شاشة القفل الكاملة

@available(iOS 16.1, *)
private struct LockScreenLiveActivityView: View {
	let context: ActivityViewContext<KsignActivityAttributes>

	private var kindLabel: String {
		context.attributes.kind == .download ? "تحميل" : "تثبيت سحابي"
	}

	var body: some View {
		HStack(spacing: 14) {
			ZStack {
				Circle()
					.stroke(Color.white.opacity(0.2), lineWidth: 5)
				Circle()
					.trim(from: 0, to: max(context.state.progress, 0.02))
					.stroke(Color.accentColor, style: StrokeStyle(lineWidth: 5, lineCap: .round))
					.rotationEffect(.degrees(-90))
				Image(systemName: context.state.stage.systemImage)
					.font(.caption)
					.foregroundStyle(.white)
			}
			.frame(width: 40, height: 40)

			VStack(alignment: .leading, spacing: 4) {
				HStack {
					Text(context.attributes.appName)
						.font(.subheadline.bold())
						.foregroundStyle(.white)
						.lineLimit(1)
					Spacer()
					Text(kindLabel)
						.font(.caption2)
						.foregroundStyle(.white.opacity(0.55))
				}
				ProgressView(value: context.state.progress)
					.tint(.accentColor)
				Text(context.state.detailText ?? context.state.stage.localizedTitle)
					.font(.caption2)
					.foregroundStyle(.white.opacity(0.7))
					.lineLimit(1)
			}

			Text("\(Int(context.state.progress * 100))%")
				.font(.headline.monospacedDigit())
				.foregroundStyle(.white)
		}
		.padding(16)
	}
}
