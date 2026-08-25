//
//  KsignWidgetBundle.swift
//  KsignWidgetExtension
//
//  ⚠️ عند إنشاء هدف "Widget Extension" في Xcode سيولّد لك تلقائياً ملفاً باسم
//  مشابه (مثلاً KsignWidgetExtensionBundle.swift) يحتوي @main struct.
//  احذف ذلك الملف المولّد تلقائياً واستخدم هذا الملف بدلاً عنه — أو فقط
//  انسخ محتواه هنا واحذف الويدجت التجريبي الذي يولّده Xcode (StaticWidget)
//  إن لم تكن تريد ودجت شاشة رئيسية عادية، واترك فقط الـ Live Activity.
//

import WidgetKit
import SwiftUI

@main
struct KsignWidgetBundle: WidgetBundle {
	var body: some Widget {
		if #available(iOS 16.1, *) {
			KsignLiveActivity()
		}
	}
}
