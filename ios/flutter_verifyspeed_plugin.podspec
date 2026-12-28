Pod::Spec.new do |s|
  s.name                = 'flutter_verifyspeed_plugin'
  s.version             = '2.0.0-rc.2'
  s.summary             = 'Phone number verification with WhatsApp, Telegram and SMS.'
  s.description         = 'Verify phone numbers in Flutter apps with the VerifySpeed service: messages and OTP codes.'
  s.homepage            = 'https://verifyspeed.com'
  s.license             = { :file => '../LICENSE' }
  s.author              = { 'VerifySpeed' => 'verifyspeeed@gmail.com' }
  s.source              = { :path => '.' }
  s.source_files        = 'flutter_verifyspeed_plugin/Sources/flutter_verifyspeed_plugin/**/*.swift'
  s.vendored_frameworks = 'flutter_verifyspeed_plugin/VerifySpeed_IOS.xcframework'
  s.dependency 'Flutter'
  s.platform            = :ios, '15.0'
  s.swift_version       = '5.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
end
