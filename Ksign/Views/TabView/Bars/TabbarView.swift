//
//  TabbarView.swift
//  feather
//
//  Created by samara on 23.03.2025.
//

import SwiftUI

struct TabbarView: View {
	@AppStorage(ToolTabVisibilityKeys.files) private var showFilesTool = false
	@AppStorage(ToolTabVisibilityKeys.tweaks) private var showTweaksTool = false
	@State private var selectedTab: TabEnum = .home

	private var visibleTabs: [TabEnum] {
		TabEnum.defaultTabs(showFiles: showFilesTool, showTweaks: showTweaksTool)
	}

	var body: some View {
		TabView(selection: $selectedTab) {
			ForEach(visibleTabs, id: \.hashValue) { tab in
				TabEnum.view(for: tab)
					.tabItem {
						Label(tab.title, systemImage: tab.icon)
					}
					.tag(tab)
			}
		}
		.onChange(of: showFilesTool) { _ in
			ensureSelectedTabIsVisible()
		}
		.onChange(of: showTweaksTool) { _ in
			ensureSelectedTabIsVisible()
		}
	}
	
	private func ensureSelectedTabIsVisible() {
		if !visibleTabs.contains(selectedTab) {
			selectedTab = visibleTabs.first ?? .settings
		}
	}
}
