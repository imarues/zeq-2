//
//  ToolsSettingsView.swift
//  KiraStore
//

import SwiftUI
import NimbleViews

enum ToolTabVisibilityKeys {
    static let files = "KiraStore.tools.showFilesTab"
    static let tweaks = "KiraStore.tools.showTweaksTab"
}

struct ToolsSettingsView: View {
    @AppStorage(ToolTabVisibilityKeys.files) private var showFilesTab = false
    @AppStorage(ToolTabVisibilityKeys.tweaks) private var showTweaksTab = false

    var body: some View {
        NBNavigationView("الأدوات") {
            Form {
                Section {
                    Toggle(isOn: filesBinding) {
                        Label("الملفات", systemImage: "folder.fill")
                    }

                    Toggle(isOn: tweaksBinding) {
                        Label("tweak", systemImage: "wrench.and.screwdriver.fill")
                    }
                } footer: {
                    Text("فعّل أداة واحدة فقط حتى تظهر في الشريط السفلي. لا يمكن إظهار الملفات و tweak بنفس الوقت.")
                }
            }
        }
    }

    private var filesBinding: Binding<Bool> {
        Binding(
            get: { showFilesTab },
            set: { newValue in
                showFilesTab = newValue
                if newValue {
                    showTweaksTab = false
                }
            }
        )
    }

    private var tweaksBinding: Binding<Bool> {
        Binding(
            get: { showTweaksTab },
            set: { newValue in
                showTweaksTab = newValue
                if newValue {
                    showFilesTab = false
                }
            }
        )
    }
}
