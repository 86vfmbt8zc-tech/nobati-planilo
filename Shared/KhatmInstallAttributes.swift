//
//  KhatmInstallAttributes.swift
//  ختم
//
//  بيانات نشاط التثبيت في الجزيرة. الملف نفسه موجود في التطبيق وفي إضافة الجزيرة:
//  أي تغيير هنا يُنسخ إلى النسخة الأخرى كما هو.
//  كل النصوص تصل جاهزة من التطبيق (اللغة المختارة وأرقام الهاتف)، فالإضافة ترسم فقط.
//

import ActivityKit
import Foundation

@available(iOS 16.2, *)
struct KhatmInstallAttributes: ActivityAttributes {
	struct ContentState: Codable, Hashable {
		/// 0 تجهيز · 1 إرسال · 2 تثبيت · 3 تم
		var stage: Int
		/// موضع الرأس على الخط من 0 إلى 1
		var line: Double
		/// النسبة نصًّا جاهزًا
		var percent: String
		/// سطر الحالة
		var status: String
		var failed: Bool
	}

	var appName: String
	/// أسماء المحطات الأربع بالترتيب
	var labels: [String]
	/// أيقونة مصغّرة (JPEG صغير جدًّا)، أو لا شيء
	var icon: Data?
	/// اتجاه الواجهة في التطبيق
	var rtl: Bool
}
