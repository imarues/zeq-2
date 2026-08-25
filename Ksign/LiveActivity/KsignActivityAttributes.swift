//
//  KsignActivityAttributes.swift
//  Ksign
//
//  ⚠️ هذا الملف يجب أن يكون Target Membership فيه مفعّل على:
//     1) تطبيق Ksign (App Target)
//     2) هدف الودجت إكستنشن (KsignWidgetExtension)
//  لأن الاثنين يحتاجان نفس التعريف حتى تتوافق البيانات بينهما.
//
//  يمثّل هذا الملف "شكل" بيانات الجزيرة التفاعلية (Live Activity / Dynamic Island)
//  المستخدمة لعرض تقدّم:
//   - التحميل العادي (زر Download / Get)
//   - التوقيع والتثبيت عبر خدمة Coco Cloud (زر Install السحابي)
//

import Foundation
#if canImport(ActivityKit)
import ActivityKit

/// نوع العملية المعروضة داخل الجزيرة التفاعلية
enum KsignActivityKind: String, Codable, Hashable {
	/// تحميل ملف IPA عادي
	case download
	/// توقيع وتثبيت عبر خدمة Coco Cloud
	case cloudInstall
}

/// مرحلة العملية الحالية — تُستخدم لعرض نص/أيقونة مناسبة
enum KsignActivityStage: String, Codable, Hashable {
	case preparing      // جاري التحضير / الإرسال
	case downloading     // جاري التحميل
	case unpackaging      // جاري فك الحزمة
	case signing         // جاري التوقيع (Coco)
	case installing       // جاري التثبيت
	case completed        // اكتمل بنجاح
	case failed           // فشلت العملية

	var localizedTitle: String {
		switch self {
		case .preparing:   return "جاري التحضير..."
		case .downloading:  return "جاري التحميل..."
		case .unpackaging:   return "جاري فك الحزمة..."
		case .signing:      return "جاري التوقيع..."
		case .installing:    return "جاري التثبيت..."
		case .completed:     return "اكتمل ✓"
		case .failed:        return "فشلت العملية"
		}
	}

	var systemImage: String {
		switch self {
		case .preparing:   return "hourglass"
		case .downloading:  return "arrow.down.circle"
		case .unpackaging:   return "shippingbox"
		case .signing:      return "signature"
		case .installing:    return "square.and.arrow.down.on.square"
		case .completed:     return "checkmark.circle.fill"
		case .failed:        return "xmark.circle.fill"
		}
	}
}

@available(iOS 16.2, *)
struct KsignActivityAttributes: ActivityAttributes {
	public struct ContentState: Codable, Hashable {
		/// النسبة المئوية 0.0 ... 1.0
		var progress: Double
		/// المرحلة الحالية للعملية
		var stage: KsignActivityStage
		/// نص إضافي اختياري (مثلاً: 12MB / 45MB)
		var detailText: String?
	}

	/// اسم التطبيق الظاهر أعلى البطاقة
	var appName: String
	/// نوع العملية: تحميل أو تثبيت سحابي
	var kind: KsignActivityKind
}
#endif
