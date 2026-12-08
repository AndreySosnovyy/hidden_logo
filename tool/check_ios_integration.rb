# Verify how Flutter integrated hidden_logo after building the iOS example.
# Run from example/ with the same Xcode selection as the build.
require 'json'
require 'open3'
require 'yaml'

mode = ARGV.first
abort 'Usage: ruby ../tool/check_ios_integration.rb spm|cocoapods' unless %w[spm cocoapods].include?(mode)

metadata = JSON.parse(File.read('.flutter-plugins-dependencies'))
enabled = metadata.fetch('swift_package_manager_enabled')
enabled = enabled.fetch('ios') if enabled.is_a?(Hash)
abort "Expected #{mode}, got swift_package_manager_enabled=#{enabled.inspect}" unless enabled == (mode == 'spm')

# Manifest.lock describes the installed sandbox. The checked-in Podfile.lock
# can still mention hidden_logo even when a pure SwiftPM build skips CocoaPods.
pod_installed = false
if File.directory?('ios/Pods')
  sandbox = YAML.safe_load(File.read('ios/Pods/Manifest.lock'), permitted_classes: [Symbol])
  pod_installed = sandbox.fetch('SPEC CHECKSUMS').key?('hidden_logo')
end

if mode == 'cocoapods'
  abort 'CocoaPods did not install hidden_logo' unless pod_installed
  exit
end
abort 'CocoaPods installed hidden_logo in the SwiftPM build' if pod_installed

name = 'FlutterGeneratedPluginSwiftPackage'
package_dir = File.join('ios/Flutter/ephemeral/Packages', name)
abort "Missing #{package_dir}/Package.swift" unless File.file?(File.join(package_dir, 'Package.swift'))

output, status = Open3.capture2('xcrun', 'swift', 'package', '--package-path', package_dir, 'dump-package')
abort "SwiftPM could not read #{package_dir}" unless status.success?
package = JSON.parse(output)

local_plugin = package.fetch('dependencies').any? do |dependency|
  dependency.fetch('fileSystem', []).any? do |local|
    (local['nameForTargetDependencyResolutionOnly'] || local.fetch('identity')) == 'hidden_logo'
  end
end
abort "#{name} has no local hidden_logo package dependency" unless local_plugin

target = package.fetch('targets').find { |item| item.fetch('name') == name }
uses_product = target && target.fetch('dependencies').any? do |dependency|
  dependency.fetch('product', []).first(2) == %w[hidden-logo hidden_logo]
end
abort "#{name} does not use product hidden-logo from package hidden_logo" unless uses_product
