//
//  TabEnum.swift
//  feather
//
//  Created by samara on 22.03.2025.
//

import SwiftUI
import NimbleViews

enum TabEnum: String, CaseIterable, Hashable {
    case home
    case files
	case sources
	case library
	case settings
	case certificates
	case appstore
    case downloader
	var title: String {
		switch self {
        case .home:         return "الرئيسية"
        case .files:        return .localized("Files")
		case .sources:     	return .localized("Sources")
		case .library: 		return .localized("Library")
		case .settings: 	return .localized("Settings")
		case .certificates:	return .localized("Certificates")
		case .appstore: 	return "KiraStore"
        case .downloader:   return "TWEAKS"
		}
	}
	
	var icon: String {
		switch self {
        case .home:         return "house.fill"
        case .files:        return "folder.fill"
		case .sources: 		return "globe.desk"
		case .library: 		return "signature"
		case .settings: 	return "gearshape.2"
		case .certificates: return "person.text.rectangle"
		case .appstore: 	return "storefront.fill"
        case .downloader:    return "wrench.and.screwdriver.fill"
		}
	}
	
	@ViewBuilder
	static func view(for tab: TabEnum) -> some View {
		switch tab {
        case .home: KiraHomeView()
        case .files: FilesView()
		case .sources: SourcesView()
		case .library: LibraryView()
		case .settings: SettingsView()
		case .certificates: NBNavigationView(.localized("Certificates")) { CertificatesView() }
		case .appstore: AppstoreView()
        case .downloader: TweaksManagerView()
		}
	}
	
	static func defaultTabs(showFiles: Bool, showTweaks: Bool) -> [TabEnum] {
		var tabs: [TabEnum] = [
            .home,
            .library,
            .appstore
        ]
		
        // الأدوات تظهر دائماً قبل الإعدادات مباشرة حتى يبقى ترتيب الشريط ثابت.
		if showFiles {
			tabs.append(.files)
		} else if showTweaks {
			tabs.append(.downloader)
		}
		
		tabs.append(.settings)
		return tabs
	}
	
	static var defaultTabs: [TabEnum] {
		defaultTabs(
			showFiles: UserDefaults.standard.bool(forKey: ToolTabVisibilityKeys.files),
			showTweaks: UserDefaults.standard.bool(forKey: ToolTabVisibilityKeys.tweaks)
		)
	}
	
	static var customizableTabs: [TabEnum] {
		return [
			.certificates
		]
	}
}
