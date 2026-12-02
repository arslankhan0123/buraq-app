# Run once, inside this folder:  powershell -ExecutionPolicy Bypass -File .\setup.ps1
# Creates the android/ios/... platform folders and adds the permissions the app needs.
$ErrorActionPreference = 'Stop'

flutter create --org com.buraq --project-name buraq_mobile --platforms=android,ios .
flutter pub get

# ---- Android ----
$m = 'android\app\src\main\AndroidManifest.xml'
$x = Get-Content $m -Raw
if ($x -notmatch 'ACCESS_FINE_LOCATION') {
  $perms = @'
    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION"/>
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>

'@
  # allow plain http:// for local development servers
  $x = $x -replace '<application', ($perms + '    <application android:usesCleartextTraffic="true"')
  Set-Content $m $x -NoNewline
  Write-Host 'AndroidManifest.xml patched.'
}

# ---- iOS ----
$p = 'ios\Runner\Info.plist'
if (Test-Path $p) {
  $i = Get-Content $p -Raw
  if ($i -notmatch 'NSLocationWhenInUseUsageDescription') {
    $add = @'
	<key>NSLocationWhenInUseUsageDescription</key>
	<string>Buraq shares your location with your workspace while you are on duty.</string>
	<key>NSLocationAlwaysAndWhenInUseUsageDescription</key>
	<string>Buraq shares your location with your workspace while you are on duty.</string>
	<key>UIBackgroundModes</key>
	<array><string>location</string></array>
	<key>NSAppTransportSecurity</key>
	<dict><key>NSAllowsArbitraryLoads</key><true/></dict>

'@
    $i = $i -replace '</dict>\s*</plist>', ($add + "</dict>`n</plist>")
    Set-Content $p $i -NoNewline
    Write-Host 'Info.plist patched.'
  }
}

Write-Host "`nDone. Start the backend with:  php artisan serve --host=0.0.0.0 --port=8000"
Write-Host "Then run the app:  flutter run"
