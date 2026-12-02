require 'xcodeproj'
require 'fileutils'
root = 'ios'
version, build = File.read('pubspec.yaml')[/^version:\s*([^\s+]+)\+(\d+)/, 0].split.last.split('+')
raise 'Missing version' unless version && build
dir = File.join(root, 'LiveActivity')
FileUtils.mkdir_p(dir)
%w[Shared.swift Bridge.swift Widget.swift Info.plist].each { |name| FileUtils.cp("tooling/live_activity/#{name}", dir) }
project = Xcodeproj::Project.open(File.join(root, 'Runner.xcodeproj'))
runner = project.targets.find { |t| t.name == 'Runner' } or raise 'Runner target missing'
raise 'Duplicate extension' if project.targets.any? { |t| t.name == 'SleepLiveActivity' }
group = project.main_group.new_group('LiveActivity', 'LiveActivity')
shared = group.new_file('Shared.swift')
bridge = group.new_file('Bridge.swift')
widget = group.new_file('Widget.swift')
group.new_file('Info.plist')
runner.add_file_references([shared, bridge])
extension = project.new_target(:app_extension, 'SleepLiveActivity', :ios, '16.2')
extension.add_file_references([shared, widget])
extension.product_reference.path = 'SleepLiveActivity.appex'
extension.product_reference.name = 'SleepLiveActivity.appex'
extension.build_configurations.each do |config|
  config.build_settings.merge!({
    'PRODUCT_BUNDLE_IDENTIFIER' => 'ru.sleeptracker.app.liveactivity',
    'PRODUCT_NAME' => 'SleepLiveActivity',
    'EXECUTABLE_NAME' => 'SleepLiveActivity',
    'WRAPPER_EXTENSION' => 'appex',
    'FULL_PRODUCT_NAME' => 'SleepLiveActivity.appex',
    'INFOPLIST_FILE' => 'LiveActivity/Info.plist',
    'GENERATE_INFOPLIST_FILE' => 'NO',
    'IPHONEOS_DEPLOYMENT_TARGET' => '16.2',
    'SWIFT_VERSION' => '5.0',
    'APPLICATION_EXTENSION_API_ONLY' => 'YES',
    'SKIP_INSTALL' => 'YES',
    'CODE_SIGNING_ALLOWED' => 'NO',
    'MARKETING_VERSION' => version,
    'CURRENT_PROJECT_VERSION' => build,
    'TARGETED_DEVICE_FAMILY' => '1',
    'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks']
  })
end
runner.build_configurations.each do |config|
  old = config.build_settings['SWIFT_ACTIVE_COMPILATION_CONDITIONS'] || '$(inherited)'
  config.build_settings['SWIFT_ACTIVE_COMPILATION_CONDITIONS'] = Array(old).join(' ') + ' SLEEP_TRACKER_APP'
end
runner.add_dependency(extension)
embed = runner.copy_files_build_phases.find { |phase| phase.name == 'Embed App Extensions' } ||
  runner.new_copy_files_build_phase('Embed App Extensions')
embed.dst_subfolder_spec = '13'
file = embed.add_file_reference(extension.product_reference, true)
file.settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }
# Flutter's Thin Binary phase reads the processed host Info.plist, which
# depends on the embedded extension. Embed before Thin Binary to avoid
# the Xcode dependency cycle reported by run 46940416239.
thin = runner.shell_script_build_phases.find { |phase| phase.name == 'Thin Binary' }
raise 'Flutter Thin Binary phase missing' unless thin
runner.build_phases.delete(embed)
runner.build_phases.insert(runner.build_phases.index(thin), embed)
raise 'Incorrect extension embed ordering' unless runner.build_phases.index(embed) < runner.build_phases.index(thin)
project.save
app = File.join(root, 'Runner', 'AppDelegate.swift')
source = File.read(app)
hook = 'let channel = FlutterMethodChannel(name: "ru.sleeptracker/sound_classifier", binaryMessenger: registrar.messenger())'
raise 'SoundAnalysis hook not found' unless source.include?(hook)
source = source.sub(hook, "SleepLiveActivityBridge.register(messenger: registrar.messenger())\n              " + hook)
File.write(app, source)
puts 'Added SleepLiveActivity extension to Runner (iOS 16.2+), containing app deployment unchanged.'
