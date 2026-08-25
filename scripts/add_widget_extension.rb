#!/usr/bin/env ruby
# frozen_string_literal: true
#
# scripts/add_widget_extension.rb
#
# يضيف هدف "KsignWidgetExtension" (Widget Extension) تلقائياً إلى
# Ksign.xcodeproj قبل عملية البناء، حتى لا تحتاج فتح Xcode يدوياً على ماك.
# يعمل هذا السكربت داخل GitHub Actions (macos runner) عبر gem "xcodeproj".
#
# آمن للتشغيل عدة مرات (Idempotent): لو الهدف موجود مسبقاً، يتجاهل ويخرج.
#
# ملاحظة: هدف "Ksign" الرئيسي يستخدم PBXFileSystemSynchronizedRootGroup على
# مجلد Ksign بالكامل (ميزة Xcode 16)، فأي ملف نضيفه داخل Ksign/ يُلتقط
# تلقائياً في هدف Ksign بدون أي تعديل هنا. لهذا السبب نتعامل مع الملفات
# عبر project.new_file بمسارات نسبية مباشرة بدل التنقيب داخل المجموعات
# الموجودة، تفادياً لأي تعارض مع تلك المجموعة المتزامنة.

require 'xcodeproj'

# ---------------------------------------------------------------------------
# ترقيع (Monkey-patch) ضروري لمشروعك تحديداً:
#
# مشروع Ksign.xcodeproj يستخدم "المجموعات المتزامنة" (Synchronized Groups —
# ميزة Xcode 16+) وفيه استثناءات عضوية (Membership Exception Sets) تُشير
# لـ Resources Build Phase. مكتبة xcodeproj (gem) الحالية (1.28.1) ما زالت
# ما تدعم هذا الشكل وتفشل بمجرد محاولة فتح المشروع بخطأ:
#   "[Xcodeproj] Type checking error: got `PBXResourcesBuildPhase` ...
#    owner class: `PBXFileSystemSynchronizedGroupBuildPhaseMembershipExceptionSet`"
#
# هذا خطأ معروف بمكتبة xcodeproj نفسها (راجع القضية #838 على GitHub)، وما
# إله علاقة بسكربتنا أو بمشروعك. الحل: نتجاوز فحص النوع لهذه الحالة تحديداً
# فقط (بدون التأثير على أي تحقق آخر)، لأن هذي الاستثناءات أصلاً موجودة
# ومضبوطة صح من Xcode نفسه ولا نحتاج نعدلها — نحتاج فقط نقدر نفتح ونحفظ
# المشروع بدون ما تفشل عملية القراءة.
Xcodeproj::Project::Object::AbstractObjectAttribute.class_eval do
  alias_method :__ksign_original_validate_value, :validate_value
  def validate_value(value)
    __ksign_original_validate_value(value)
  rescue RuntimeError => e
    raise unless e.message.include?('MembershipExceptionSet')
    warn "⚠️ تجاوزت فحص نوع غير مدعوم بعد بمكتبة xcodeproj (Xcode 16+ synchronized group exception) — لا يؤثر على البناء."
    value
  end
end

# ترقيع ثانٍ لنفس السبب: عند حفظ المشروع (project.save) مكتبة xcodeproj تحاول
# تكوين تعليق توضيحي (annotation) لنفس النوع من الكائنات وتستدعي `.name` على
# Build Phase ما عنده هذي الخاصية أصلاً (قضية #12824 المعروفة بالمكتبة)،
# فتفشل بـ NoMethodError. نتجاوزها بنفس الطريقة — لا تؤثر على محتوى المشروع.
if defined?(Xcodeproj::Project::Object::PBXFileSystemSynchronizedGroupBuildPhaseMembershipExceptionSet)
  Xcodeproj::Project::Object::PBXFileSystemSynchronizedGroupBuildPhaseMembershipExceptionSet.class_eval do
    define_method(:display_name) { 'Exceptions' }
  end
end
# ---------------------------------------------------------------------------

PROJECT_PATH  = 'Ksign.xcodeproj'
HOST_TARGET   = 'Ksign'
WIDGET_TARGET = 'KsignWidgetExtension'
WIDGET_DIR    = 'KsignWidget'
SHARED_FILE   = 'Ksign/LiveActivity/KsignActivityAttributes.swift'

project = Xcodeproj::Project.open(PROJECT_PATH)

if project.targets.any? { |t| t.name == WIDGET_TARGET }
  puts "✅ الهدف '#{WIDGET_TARGET}' موجود مسبقاً — تخطي."
  exit 0
end

host_target = project.targets.find { |t| t.name == HOST_TARGET }
raise "❌ لم يتم إيجاد الهدف الرئيسي '#{HOST_TARGET}'" unless host_target

host_bundle_id = host_target.build_configurations.first.build_settings['PRODUCT_BUNDLE_IDENTIFIER']
raise '❌ لم يتم إيجاد PRODUCT_BUNDLE_IDENTIFIER للهدف الرئيسي' unless host_bundle_id

widget_bundle_id = "#{host_bundle_id}.#{WIDGET_TARGET}"

puts "➕ إنشاء هدف '#{WIDGET_TARGET}' ببندل آيدي: #{widget_bundle_id}"

# MARK: - إنشاء الهدف

widget_target = project.new_target(:app_extension, WIDGET_TARGET, :ios, '16.2')

# MARK: - إضافة ملفات مصدر الودجت (KsignWidget/*.swift) + الملف المشترك

source_paths = Dir.glob("#{WIDGET_DIR}/*.swift").sort
source_paths << SHARED_FILE unless source_paths.include?(SHARED_FILE)

source_paths.each do |relative_path|
  raise "❌ الملف غير موجود: #{relative_path}" unless File.exist?(relative_path)

  file_ref = project.new_file(relative_path)
  widget_target.source_build_phase.add_file_reference(file_ref) unless
    widget_target.source_build_phase.files_references.include?(file_ref)
end

# MARK: - Info.plist الخاص بالودجت

project.new_file("#{WIDGET_DIR}/Info.plist")

# MARK: - ربط الفريموركات المطلوبة

%w[WidgetKit SwiftUI ActivityKit].each do |framework|
  ref = project.frameworks_group.new_reference("System/Library/Frameworks/#{framework}.framework")
  ref.source_tree = 'SDKROOT'
  ref.name = "#{framework}.framework"
  widget_target.frameworks_build_phase.add_file_reference(ref)
end

# MARK: - إعدادات البناء

widget_target.build_configurations.each do |config|
  config.build_settings['PRODUCT_BUNDLE_IDENTIFIER']  = widget_bundle_id
  config.build_settings['INFOPLIST_FILE']             = "#{WIDGET_DIR}/Info.plist"
  config.build_settings['GENERATE_INFOPLIST_FILE']    = 'NO'
  config.build_settings['SWIFT_VERSION']              = '5.0'
  config.build_settings['IPHONEOS_DEPLOYMENT_TARGET']  = '16.2'
  config.build_settings['TARGETED_DEVICE_FAMILY']      = '1,2'
  config.build_settings['SKIP_INSTALL']                = 'YES'
  config.build_settings['CODE_SIGNING_ALLOWED']        = 'NO'
  config.build_settings['CODE_SIGNING_REQUIRED']       = 'NO'
  config.build_settings['CODE_SIGN_IDENTITY']          = ''
  config.build_settings['LD_RUNPATH_SEARCH_PATHS'] = [
    '$(inherited)',
    '@executable_path/Frameworks',
    '@executable_path/../../Frameworks'
  ]
  config.build_settings['MARKETING_VERSION']      = '1.0'
  config.build_settings['CURRENT_PROJECT_VERSION'] = '1'
end

# MARK: - تضمين الإكستنشن داخل التطبيق الرئيسي (Embed Foundation Extensions)

embed_phase = host_target.copy_files_build_phases.find { |p| p.name == 'Embed Foundation Extensions' }
embed_phase ||= host_target.new_copy_files_build_phase('Embed Foundation Extensions')
embed_phase.dst_subfolder_spec = '13' # PlugIns
embed_phase.dst_path = ''

build_file = embed_phase.add_file_reference(widget_target.product_reference, true)
build_file.settings ||= {}
build_file.settings['ATTRIBUTES'] = ['RemoveHeadersOnCopy']

# MARK: - ربط الاعتمادية (Target Dependency)

host_target.add_dependency(widget_target)

# MARK: - إبقاء التطبيق الرئيسي متوافقاً مع البناء غير الموقّع (makefile الحالي)

host_target.build_configurations.each do |config|
  config.build_settings['CODE_SIGNING_ALLOWED']  ||= 'NO'
  config.build_settings['CODE_SIGNING_REQUIRED'] ||= 'NO'
end

project.save

puts "✅ تم إنشاء وربط هدف '#{WIDGET_TARGET}' بنجاح."
