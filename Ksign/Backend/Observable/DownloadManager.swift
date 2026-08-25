//
//  enum.swift
//  Feather
//
//  Created by samara on 3.05.2025.
//

import Foundation
import Combine
import UIKit.UIImpactFeedbackGenerator
import SwiftUI // For ByteCountFormatter
import UserNotifications

// Import the error handlers module
@_exported import class UIKit.UIImpactFeedbackGenerator
// DownloadIntent موجود في Ksign/Models/DownloadIntent.swift

class Download: Identifiable, @unchecked Sendable, ObservableObject {
	@Published var progress: Double = 0.0
	@Published var bytesDownloaded: Int64 = 0
	@Published var totalBytes: Int64 = 0
	@Published var unpackageProgress: Double = 0.0
	
	var overallProgress: Double {
		onlyArchiving
		? unpackageProgress
		: (0.3 * unpackageProgress) + (0.7 * progress)
	}

	var formattedFileSize: String {
		return totalBytes.formattedByteCount
	}
	
	var progressText: String {
		if unpackageProgress > 0 {
			return "\(Int(unpackageProgress * 100))%"
		}
		let downloadedStr = bytesDownloaded.formattedByteCount
		let totalStr = totalBytes.formattedByteCount
		return "\(downloadedStr) / \(totalStr) (\(Int(progress * 100))%)"
	}
    var task: URLSessionDownloadTask?
    var resumeData: Data?
    @Published var isPaused: Bool = false
    @Published var isPausePending: Bool = false
	/// الهدف الذي اختاره المستخدم من بوب الخيارات عند الضغط على Get
	var intent: DownloadIntent = .downloadOnly

	let id: String
	let url: URL
	let fileName: String
	let onlyArchiving: Bool

    init(
		id: String,
		url: URL,
		onlyArchiving: Bool = false,
		intent: DownloadIntent = .downloadOnly
	) {
		self.id = id
        self.url = url
		self.onlyArchiving = onlyArchiving
        self.fileName = url.lastPathComponent
		self.intent = intent
    }
}

class DownloadManager: NSObject, ObservableObject {
	static let shared = DownloadManager()
	
    @Published var downloads: [Download] = []
	
	var manualDownloads: [Download] {
		downloads.filter { isManualDownload($0.id) }
	}
	
    private var _session: URLSession!
    
    private func _updateBackgroundAudioState() {
        if #unavailable(iOS 26.0){
            let hasActiveDownload = downloads.contains { download in
                !download.isPaused && !download.isPausePending
            }

            if hasActiveDownload {
                BackgroundAudioManager.shared.start()
            } else  {
                BackgroundAudioManager.shared.stop()
            }
        }
    }
    
    // ✅ مصفوفة لحفظ UIBackgroundTaskIdentifier لكل تحميل
    private var _bgTasks: [String: UIBackgroundTaskIdentifier] = [:]

    override init() {
        super.init()
        // default session — يشتغل بشكل طبيعي، والخلفية تتعامل معها UIBackgroundTask
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest  = 300   // 5 دقائق لكل request
        configuration.timeoutIntervalForResource = 600   // 10 دقائق للعملية كاملة
        configuration.waitsForConnectivity = true
        _session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
    }
    
    func startDownload(
		from url: URL,
		id: String = UUID().uuidString,
		intent: DownloadIntent = .downloadOnly
	) -> Download {
        if let existingDownload = downloads.first(where: { $0.url == url }) {
            resumeDownload(existingDownload)
            return existingDownload
        }
        print(id)
		let download = Download(id: id, url: url, intent: intent)
        
        let task = _session.downloadTask(with: url)
        download.task = task
        task.resume()
        
        downloads.append(download)
        // ✅ لو كان تحميل يدوي (Get) — أظهر التنويه السفلي للمستخدم
        if isManualDownload(id) {
            DispatchQueue.main.async {
                SigningToastManager.shared.showDownload(fileName: url.lastPathComponent)
                // ✅ ابدأ الجزيرة التفاعلية (Dynamic Island) لعرض تقدّم التحميل
                if #available(iOS 16.1, *) {
                    LiveActivityManager.shared.start(
                        id: id,
                        appName: url.lastPathComponent,
                        kind: .download,
                        stage: .preparing,
                        progress: 0
                    )
                }
            }
        }
        // ✅ أبدأ UIBackgroundTask كحماية إضافية أثناء بدء الطلب
        _startBgTask(for: download)
		if #available(iOS 26.0, *) {
			BackgroundTaskManager.shared.startTask(for: id, filename: url.lastPathComponent)
		} else {
			_updateBackgroundAudioState()
		}
        return download
    }
	
	func startArchive(
		from url: URL,
		id: String = UUID().uuidString
	) -> Download {
		let download = Download(id: id, url: url, onlyArchiving: true)
		downloads.append(download)
		_updateBackgroundAudioState()
		return download
	}
    
    func resumeDownload(_ download: Download) {
        guard download.isPaused, !download.isPausePending else { return }

        let task: URLSessionDownloadTask

        if let resumeData = download.resumeData, !resumeData.isEmpty {
            // ✅ إذا السيرفر يدعم الاستكمال، نكمل من نفس النقطة.
            task = _session.downloadTask(withResumeData: resumeData)
        } else {
            // ✅ بعض روابط IPA ما ترجع resumeData. هنا نخلي زر Pause يشتغل فعلياً،
            // وعند الاستئناف نبدأ التحميل من الصفر بدل ما يعلق الزر.
            download.progress = 0
            download.bytesDownloaded = 0
            download.totalBytes = 0
            task = _session.downloadTask(with: download.url)
        }

        download.task = task
        download.resumeData = nil
        download.isPaused = false
        download.isPausePending = false
        task.resume()

        _startBgTask(for: download)
        if #available(iOS 26.0, *) {
            BackgroundTaskManager.shared.startTask(for: download.id, filename: download.fileName)
        } else {
            _updateBackgroundAudioState()
        }
    }
    
    func pauseDownload(_ download: Download) {
        guard !download.isPaused, !download.isPausePending, download.unpackageProgress == 0 else { return }

        guard let task = download.task else {
            download.isPaused = true
            download.isPausePending = false
            return
        }

        // ✅ نخلي الحالة Pausing مباشرة حتى الـ delegate لا يحذف التحميل باعتباره خطأ.
        download.isPaused = true
        download.isPausePending = true

        task.cancel(byProducingResumeData: { resumeData in
            DispatchQueue.main.async {
                if let resumeData, !resumeData.isEmpty {
                    download.resumeData = resumeData
                } else {
                    // السيرفر لا يدعم الاستكمال؛ يبقى التحميل متوقف، والاستئناف يبدأ من الصفر.
                    download.resumeData = nil
                }

                download.task = nil
                download.isPaused = true
                download.isPausePending = false
                self._endBgTask(for: download.id)
                self._updateBackgroundAudioState()
            }
        })
    }

    func cancelDownload(_ download: Download) {
        download.isPaused = false
        download.isPausePending = false
        download.resumeData = nil
        download.task?.cancel()
        _endBgTask(for: download.id)   // ✅ أنهِ الـ background task
        if isManualDownload(download.id), #available(iOS 16.1, *) {
            LiveActivityManager.shared.cancel(id: download.id)
        }
        if let index = downloads.firstIndex(where: { $0.id == download.id }) {
            downloads.remove(at: index)
            _updateBackgroundAudioState()
            if #available(iOS 26.0, *) {
                BackgroundTaskManager.shared.stopTask(for: download.id, success: false)
            }
        }
    }

    // MARK: - UIBackgroundTask Helpers

    private func _startBgTask(for download: Download) {
        _endBgTask(for: download.id)

        let taskID = UIApplication.shared.beginBackgroundTask(
            withName: "Download-\(download.fileName)"
        ) { [weak self] in
            // Expiration — iOS أوشك على إيقاف الخلفية، أنهِ المهمة بأمان
            self?._endBgTask(for: download.id)
        }
        _bgTasks[download.id] = taskID
    }

    private func _endBgTask(for id: String) {
        guard let taskID = _bgTasks[id], taskID != .invalid else { return }
        UIApplication.shared.endBackgroundTask(taskID)
        _bgTasks.removeValue(forKey: id)
    }
    
	func isManualDownload(_ string: String) -> Bool {
		return string.contains("FeatherManualDownload")
	}
	
	func getDownload(by id: String) -> Download? {
		return downloads.first(where: { $0.id == id })
	}
	
	func getDownloadIndex(by id: String) -> Int? {
		return downloads.firstIndex(where: { $0.id == id })
	}
	
	func getDownloadTask(by task: URLSessionDownloadTask) -> Download? {
		return downloads.first(where: { $0.task == task })
	}
}

extension DownloadManager: URLSessionDownloadDelegate {
	
	func handlePachageFile(
		url: URL,
		dl: Download?,
		completion: @escaping (Error?) -> Void
	) {
		FR.handlePackageFile(url, download: dl) { err in
			if let error = err {
				let generator = UINotificationFeedbackGenerator()
				generator.notificationOccurred(.error)
				print("Package handling error: \(error.localizedDescription)")
				if let nsError = error as? NSError {
					if nsError.domain == NSPOSIXErrorDomain && nsError.code == 28 {
						print("No space left on device")
					} else if nsError.domain == NSCocoaErrorDomain {
						print("Cocoa error: \(nsError.localizedDescription)")
					}
				}
				let errorString = String(describing: error)
				if errorString.contains("notEnoughDiskSpace") {
					print("Not enough disk space for extraction")
				} else if errorString.contains("payloadNotFound") {
					print("Payload folder not found in archive")
				}
			}
			DispatchQueue.main.async {
				if let dl = dl, let index = DownloadManager.shared.getDownloadIndex(by: dl.id) {
					DownloadManager.shared.downloads.remove(at: index)
				}
				// ✅ أنهِ الجزيرة التفاعلية لهذا التحميل (نجاح أو فشل)
				if let dl = dl, DownloadManager.shared.isManualDownload(dl.id), #available(iOS 16.1, *) {
					LiveActivityManager.shared.end(
						id: dl.id,
						stage: err == nil ? .completed : .failed,
						detailText: err == nil ? nil : err?.localizedDescription
					)
				}
				if err == nil {
					// ✅ أرسل إشعار حسب الـ intent المختار
					let intent = dl?.intent ?? .downloadOnly
					self._notifyDownloadCompleted(fileName: url.lastPathComponent, intent: intent)
					// ✅ أخفِ التنويه عند اكتمال التحميل
					DispatchQueue.main.async {
						SigningToastManager.shared.dismissDownload()
					}
				}
				completion(err)
			}
		}
	}

	func handlePachageFile(url: URL, dl: Download?) async throws {
		try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
			self.handlePachageFile(url: url, dl: dl) { err in
				if let error = err {
					continuation.resume(throwing: error)
				} else {
					continuation.resume()
				}
			}
		}
	}
	
	func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
		guard let download = getDownloadTask(by: downloadTask) else { return }
		
		var downloadDir: URL
		if !OptionsManager.shared.options.saveAppStoreDownloadsToDownloadsFolder {
			let tempDirectory = FileManager.default.temporaryDirectory
			downloadDir = tempDirectory.appendingPathComponent("FeatherDownloads", isDirectory: true)
		} else {
			downloadDir = URL.documentsDirectory.appendingPathComponent("Downloads")
		}
		
		do {
			try FileManager.default.createDirectoryIfNeeded(at: downloadDir)
			let suggestedFileName = downloadTask.response?.suggestedFilename ?? download.fileName
			let destinationURL = downloadDir.appendingPathComponent(suggestedFileName)
			try FileManager.default.removeFileIfNeeded(at: destinationURL)
			try FileManager.default.moveItem(at: location, to: destinationURL)
			self.handlePachageFile(url: destinationURL, dl: download) { err in
				if let error = err {
					print("Error handling downloaded file: \(error.localizedDescription)")
				}
				// ✅ أنهِ الـ background task بعد اكتمال المعالجة
				self._endBgTask(for: download.id)
			}
		} catch {
			// ✅ أنهِ الـ background task عند الخطأ أيضاً
			self._endBgTask(for: download.id)
			print("Error handling downloaded file: \(error.localizedDescription)")
		}
	}
    
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard let download = getDownloadTask(by: downloadTask) else { return }
        
        DispatchQueue.main.async {
            download.progress = totalBytesExpectedToWrite > 0
			? Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
			: 0
            download.bytesDownloaded = totalBytesWritten
            download.totalBytes = totalBytesExpectedToWrite
            if #available(iOS 26.0, *) {
                BackgroundTaskManager.shared.updateProgress(for: download.id, progress: download.overallProgress)
            }
            // ✅ حدّث الجزيرة التفاعلية إن كان هذا تحميلاً يدوياً
            if self.isManualDownload(download.id), #available(iOS 16.1, *) {
                LiveActivityManager.shared.update(
                    id: download.id,
                    stage: .downloading,
                    progress: download.overallProgress,
                    detailText: download.progressText
                )
            }
        }
    }
    
    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard
			let _ = error,
			let downloadTask = task as? URLSessionDownloadTask,
			let download = getDownloadTask(by: downloadTask)
		else {
			return
		}

		// ✅ الإصلاح: لو isPaused = true يعني الـ error جاء من cancel(byProducingResumeData:)
		// وليس خطأ حقيقي — لا نحذف التحميل حتى تبقى البطاقة والزر ظاهرين
		if download.isPaused { return }

		DispatchQueue.main.async {
			if let index = self.getDownloadIndex(by: download.id) {
				self.downloads.remove(at: index)
			}
		}
    }
    
    
    /// يرسل إشعار push عند اكتمال التحميل — المحتوى يختلف حسب الـ intent
    private func _notifyDownloadCompleted(fileName: String, intent: DownloadIntent) {
        let content = UNMutableNotificationContent()
        content.sound = .default

        switch intent {
        case .downloadOnly:
            content.title = "✅ اكتمل التحميل"
            content.body  = fileName
            // لا يوجد userInfo خاص — فتح الإشعار ما يسوي شيء إضافي

        case .downloadAndSign:
            content.title = "✅ اكتمل التحميل — افتح للتوقيع"
            content.body  = fileName
            content.userInfo = ["action": "openSigning", "fileName": fileName]
            // 🔔 أطلق NotificationCenter محلي — نمرر fileName حتى LibraryView يطابق التطبيق بدقة
            // نضيف delay 0.8ث لضمان اكتمال حفظ CoreData قبل البحث
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                NotificationCenter.default.post(
                    name: NSNotification.Name("ksign.openSigningForLatestApp"),
                    object: nil,
                    userInfo: ["fileName": fileName]
                )
            }

        case .downloadAndInstall:
            content.title = "✅ اكتمل التحميل — جاري التوقيع والتثبيت"
            content.body  = fileName
            content.userInfo = ["action": "signAndInstall", "fileName": fileName]
            // 🔔 delay 0.8ث لضمان اكتمال CoreData ثم نمرر fileName للمطابقة
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                NotificationCenter.default.post(
                    name: NSNotification.Name("ksign.signAndInstallLatest"),
                    object: nil,
                    userInfo: ["fileName": fileName]
                )
            }
        }

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
        let request = UNNotificationRequest(
            identifier: "download.\(fileName).\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request) { error in
            if let error { print("Failed to schedule notification: \(error.localizedDescription)") }
        }
    }
}
