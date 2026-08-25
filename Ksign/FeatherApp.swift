//
//  FeatherApp.swift
//  Feather
//
//  Created byd samara on 10.04.2025.
//

import SwiftUI
import Nuke
import OSLog
import IDeviceSwift
import UserNotifications

@main
struct FeatherApp: App {
	@UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
	let heartbeat = HeartbeatManager.shared
	@StateObject var downloadManager = DownloadManager.shared
	@StateObject var accentColorManager = AccentColorManager.shared
    @StateObject var extractManager = ExtractManager.shared
	@StateObject var logsManager = LogsManager.shared
	// ✅ Toast manager عالمي يُحقن في كل الشاشات
	@StateObject var signingToast = SigningToastManager.shared
	let storage = Storage.shared

	var body: some Scene {
		WindowGroup {
			ZStack(alignment: .bottom) {
				// ── خلفية Liquid Glass المستوحاة من MultiApp-iKiraPlus ──
				KiraGlassBackground()
					.ignoresSafeArea()

				// ── المحتوى الأصلي ──
				VStack(spacing: 0) {
					ExtractHeaderView(extractManager: extractManager)
						.transition(.move(edge: .top).combined(with: .opacity))
					VariedTabbarView()
						.environment(\.managedObjectContext, storage.context)
						.onOpenURL(perform: _handleURL)
				}
				.animation(.smooth, value: extractManager.extractItems.description)
				.animation(.smooth, value: downloadManager.manualDownloads.count)
				.onReceive(accentColorManager.objectWillChange) { _ in
					accentColorManager.updateGlobalTintColor()
				}
				.onAppear {
					accentColorManager.updateGlobalTintColor()
					if logsManager.isCapturing { logsManager.startCapture() }
				}

				// ✅ البطاقة الموحّدة — تعرف ارتفاع التابار بنفسها عبر GeometryReader
				// تظهر فوق التابار مباشرة، وتدعم الإخفاء لدائرة عائمة
				DownloadHeaderView(downloadManager: downloadManager)
					.zIndex(998)
					.ignoresSafeArea()
					.allowsHitTesting(true)

				// ✅ Toast التوقيع السحابي (زر تثبيت) — منفصل عن التحميل
				if case .signing = signingToast.mode, signingToast.isVisible {
					SigningBackgroundToast(manager: signingToast)
						.zIndex(999)
						.ignoresSafeArea(edges: .bottom)
				}
			}
			// ✅ حقن الـ manager في بيئة الـ Views
			.environmentObject(signingToast)
		}
	}
	
	private func _handleURL(_ url: URL) {
		if url.scheme == "ksign" || url.scheme == "kirastore" {
			if let fullPath = url.validatedScheme(after: "/source/") {
				FR.handleSource(fullPath) { }
			}
			
			if
				let fullPath = url.validatedScheme(after: "/install/"),
				let downloadURL = URL(string: fullPath)
			{
				_ = DownloadManager.shared.startDownload(from: downloadURL, id: "FeatherManualDownload_\(UUID().uuidString)")
			}
		} else {
			if url.pathExtension == "ipa" || url.pathExtension == "tipa" {
				if FileManager.default.isFileFromFileProvider(at: url) {
					guard url.startAccessingSecurityScopedResource() else { return }
					FR.handlePackageFile(url) { _ in }
				} else {
					FR.handlePackageFile(url) { _ in }
				}
				
				return
			}
			
            if url.pathExtension == "ksign" {
                UIAlertController.showAlertWithOk(title: .localized("Error"), message: .localized("KiraStore certificate file (.ksign) is now unsupported from v1.5.1, please use .p12 and .mobileprovision instead."))
            }
		}
	}
}

// MARK: - AppDelegate

class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {

        // ✅ سجّل AppDelegate كـ delegate للإشعارات
        UNUserNotificationCenter.current().delegate = self

        // ✅ فعّل ستايل الأشرطة الزجاجية (Liquid Glass) بلون ثيم MultiApp-iKiraPlus
        KiraGlassUIKitStyle.apply()

        // ✅ اطلب إذن الإشعارات عند أول فتح للتطبيق — مرة واحدة فقط
        let hasAskedNotifications = UserDefaults.standard.bool(forKey: "ksign.hasAskedNotifications")
        if !hasAskedNotifications {
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                UserDefaults.standard.set(true, forKey: "ksign.hasAskedNotifications")
            }
        }

        _createPipeline()
        _createSourcesDirectory()
        if !UserDefaults.standard.bool(forKey: "hasInitializedBuiltInSources") {
            _initializeBuiltInSources()
            UserDefaults.standard.set(true, forKey: "hasInitializedBuiltInSources")
        }
        
        _clean()
        _copyServerCertificates()
        _addDefaultCertificates()

#if SERVER
        _downloadSSLCertificates()
#endif
        return true
    }

    // MARK: - UNUserNotificationCenterDelegate

    // ✅ يعرض الإشعار حتى لو التطبيق مفتوح في المقدمة
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    // ✅ لما يضغط المستخدم على الإشعار — ينفذ الإجراء حسب action
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        let action   = userInfo["action"] as? String
        let fileName = userInfo["fileName"] as? String

        if action == "openSigning" {
            // ✅ الخيار الثاني: افتح المكتبة وافتح شاشة التوقيع لآخر تطبيق أضيف
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                NotificationCenter.default.post(
                    name: NSNotification.Name("ksign.openSigningForLatestApp"),
                    object: nil,
                    userInfo: fileName.map { ["fileName": $0] }
                )
            }
        } else if action == "autoInstall" {
            // ✅ الخيار الثالث (قديم): ثبّت مباشرة — نفس منطق feather.installApp الموجود
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                NotificationCenter.default.post(
                    name: NSNotification.Name("feather.installApp"),
                    object: nil
                )
            }
        } else if action == "signAndInstall" {
            // ✅ الخيار الثالث (جديد): افتح شاشة التوقيع مع signAndInstall=true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                NotificationCenter.default.post(
                    name: NSNotification.Name("ksign.signAndInstallLatest"),
                    object: nil,
                    userInfo: fileName.map { ["fileName": $0] }
                )
            }
        } else if let itms = userInfo["itmsURL"] as? String,
                  let url = URL(string: itms) {
            // itms install link من التوقيع السحابي
            UIApplication.shared.open(url)
        }

        completionHandler()
    }

    // MARK: - Private Setup

    private func _initializeBuiltInSources() {
        Storage.shared.addBuiltInSources()
    }

    private func _createPipeline() {
        DataLoader.sharedUrlCache.diskCapacity = 0

        let pipeline = ImagePipeline {
            let dataLoader: DataLoader = {
                let config = URLSessionConfiguration.default
                config.urlCache = nil
                return DataLoader(configuration: config)
            }()
            let dataCache = try? DataCache(name: "thewonderofyou.Feather.datacache")
            let imageCache = Nuke.ImageCache()
            dataCache?.sizeLimit = 500 * 1024 * 1024
            imageCache.costLimit = 100 * 1024 * 1024
            $0.dataCache = dataCache
            $0.imageCache = imageCache
            $0.dataLoader = dataLoader
            $0.dataCachePolicy = .automatic
            $0.isStoringPreviewsInMemoryCache = false
        }

        ImagePipeline.shared = pipeline
    }

    private func _createSourcesDirectory() {
        let fileManager = FileManager.default
        let appDirectory = URL.documentsDirectory.appendingPathComponent("App")
        try? fileManager.createDirectoryIfNeeded(at: appDirectory)
        let directories = ["Signed", "Unsigned", "Archives", "Server", "Tweaks"].map {
            appDirectory.appendingPathComponent($0)
        }
        for url in directories {
            try? fileManager.createDirectoryIfNeeded(at: url)
        }
    }

    private func _clean() {
        let fileManager = FileManager.default
        let tmpDirectory = fileManager.temporaryDirectory
        if let files = try? fileManager.contentsOfDirectory(atPath: tmpDirectory.path()) {
            for file in files {
                try? fileManager.removeItem(atPath: tmpDirectory.appendingPathComponent(file).path())
            }
        }
    }

    private func _copyServerCertificates() {
        let fileManager = FileManager.default
        let serverDirectory = URL.documentsDirectory.appendingPathComponent("App/Server")
        try? fileManager.createDirectoryIfNeeded(at: serverDirectory)
        let filesToCopy = ["server.crt", "server.pem", "commonName.txt"]
        for fileName in filesToCopy {
            guard let bundleURL = Bundle.main.url(
                forResource: fileName.components(separatedBy: ".").first!,
                withExtension: fileName.components(separatedBy: ".").last!
            ) else {
                print("File \(fileName) not found in app bundle")
                continue
            }
            let destinationURL = serverDirectory.appendingPathComponent(fileName)
            try? fileManager.removeItem(at: destinationURL)
            do {
                try fileManager.copyItem(at: bundleURL, to: destinationURL)
            } catch {
                print("Error copying \(fileName): \(error)")
            }
        }
    }

    private func _addDefaultCertificates() {
        guard let signingAssetsURL = Bundle.main.url(forResource: "signing-assets", withExtension: nil)
        else { return }

        do {
            let folderContents = try FileManager.default.contentsOfDirectory(
                at: signingAssetsURL,
                includingPropertiesForKeys: nil,
                options: .skipsHiddenFiles
            )

            for folderURL in folderContents {
                guard folderURL.hasDirectoryPath else { continue }

                let certName     = folderURL.lastPathComponent
                let p12Url       = folderURL.appendingPathComponent("cert.p12")
                let provisionUrl = folderURL.appendingPathComponent("cert.mobileprovision")
                let passwordUrl  = folderURL.appendingPathComponent("cert.txt")

                guard
                    FileManager.default.fileExists(atPath: p12Url.path),
                    FileManager.default.fileExists(atPath: provisionUrl.path),
                    FileManager.default.fileExists(atPath: passwordUrl.path)
                else {
                    Logger.misc.warning("Skipping \(certName): missing required files")
                    continue
                }

                let p12Data = (try? Data(contentsOf: p12Url)) ?? Data()
                let hashKey = "feather.importedCert." + p12Data.sha256HexPrefix()

                guard UserDefaults.standard.bool(forKey: hashKey) == false else {
                    Logger.misc.info("Cert \(certName) already imported, skipping")
                    continue
                }

                let password = try String(contentsOf: passwordUrl, encoding: .utf8)
                    .trimmingCharacters(in: .whitespacesAndNewlines)

                FR.handleCertificateFiles(
                    p12URL: p12Url,
                    provisionURL: provisionUrl,
                    p12Password: password,
                    certificateName: certName
                ) { _ in
                    UserDefaults.standard.set(true, forKey: hashKey)
                }
            }
        } catch {
            Logger.misc.error("Failed to list signing-assets: \(error)")
        }
    }

#if SERVER
    private func _downloadSSLCertificates() {
        let serverURL = "https://backloop.dev/pack.json"
        FR.downloadSSLCertificates(from: serverURL) { success in
            print(success ? "SSL certificates downloaded successfully" : "Failed to download SSL certificates")
        }
    }
#endif
}
