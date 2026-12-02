# One-click: creates an Android emulator (first time), boots it, starts the Laravel backend
# and runs the Flutter app on the emulator.
#   powershell -ExecutionPolicy Bypass -File D:\Projects\buraq-app\run_on_emulator.ps1
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

$sdk = "$env:LOCALAPPDATA\Android\Sdk"
$env:Path += ";C:\src\flutter\bin;$sdk\platform-tools;$sdk\emulator"
$avdName = 'buraq_pixel'

# avdmanager/sdkmanager need Java: use the JDK bundled with Android Studio
if (-not $env:JAVA_HOME -or -not (Test-Path "$env:JAVA_HOME\bin\java.exe")) {
  $jdk = @('C:\Program Files\Android\Android Studio\jbr', 'C:\Program Files\Android\Android Studio\jre') |
    Where-Object { Test-Path "$_\bin\java.exe" } | Select-Object -First 1
  if (-not $jdk) { throw 'Java not found. Install Android Studio (it bundles a JDK) or set JAVA_HOME.' }
  $env:JAVA_HOME = $jdk
}
$env:Path = "$env:JAVA_HOME\bin;$env:Path"

$backend = 'D:\Projects\buraq-admin-panel'

# ---- 1. avdmanager (needs "Android SDK Command-line Tools") ----
$avdm = Get-ChildItem "$sdk\cmdline-tools" -Recurse -Filter avdmanager.bat -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $avdm) { throw 'avdmanager not found. Android Studio > SDK Manager > SDK Tools > tick "Android SDK Command-line Tools" > Apply.' }

# ---- 2. create the emulator once ----
$existing = & "$sdk\emulator\emulator.exe" -list-avds
if ($existing -notcontains $avdName) {
  $img = Get-ChildItem "$sdk\system-images" -Directory | ForEach-Object {
    $api = $_.Name
    Get-ChildItem $_.FullName -Directory | ForEach-Object {
      $tag = $_.Name
      Get-ChildItem $_.FullName -Directory | ForEach-Object { [pscustomobject]@{ api = $api; tag = $tag; abi = $_.Name } }
    }
  } | Where-Object { $_.abi -eq 'x86_64' } | Select-Object -First 1
  if (-not $img) { throw 'No x86_64 system image found in the Android SDK.' }
  $pkg = "system-images;$($img.api);$($img.tag);$($img.abi)"
  Write-Host "Creating emulator '$avdName' from $pkg"
  'no' | & $avdm.FullName create avd -n $avdName -k $pkg -d pixel_6 --force
  if ((& "$sdk\emulator\emulator.exe" -list-avds) -notcontains $avdName) {
    throw "Could not create the emulator '$avdName' - see the error above."
  }
}

# ---- 3. boot the emulator ----
$running = (& adb devices) -match 'emulator-\d+\s+device'
if (-not $running) {
  Start-Process "$sdk\emulator\emulator.exe" -ArgumentList '-avd', $avdName
}
Write-Host 'Waiting for the emulator to boot (first boot can take a few minutes)...'
& adb wait-for-device
$deadline = (Get-Date).AddMinutes(8)
do {
  Start-Sleep 5
  $boot = (& adb shell getprop sys.boot_completed 2>$null) -join ''
} until ($boot.Trim() -eq '1' -or (Get-Date) -gt $deadline)
if ($boot.Trim() -ne '1') { throw 'Emulator did not finish booting in time.' }
$device = ((& adb devices) | Select-String 'emulator-\d+' | Select-Object -First 1).Matches.Value
Write-Host "Emulator ready: $device"

# ---- 4. start the Laravel backend in its own window ----
$php = (Get-Command php -ErrorAction SilentlyContinue).Source
if (-not $php) { $php = (Get-ChildItem 'C:\laragon\bin\php' -Recurse -Filter php.exe -ErrorAction SilentlyContinue | Select-Object -First 1).FullName }
if ($php) {
  $up = $false
  try { Invoke-WebRequest 'http://127.0.0.1:8000' -UseBasicParsing -TimeoutSec 3 | Out-Null; $up = $true } catch { if ($_.Exception.Response) { $up = $true } }
  if (-not $up) {
    Start-Process powershell -ArgumentList '-NoExit', '-Command', "Set-Location '$backend'; & '$php' artisan serve --port=8000"
    Start-Sleep 4
  }
} else {
  Write-Warning 'php not found - start the backend yourself: php artisan serve --port=8000'
}

# ---- 4b. Android NDK (Gradle's own auto-install breaks on Windows because of the ';' in the package name) ----
$ndk = '28.2.13676358'
if (-not (Test-Path "$sdk\ndk\$ndk\source.properties")) {
  $sdkm = Get-ChildItem "$sdk\cmdline-tools" -Recurse -Filter sdkmanager.bat -ErrorAction SilentlyContinue | Select-Object -First 1
  if (-not $sdkm) { throw 'sdkmanager not found (install "Android SDK Command-line Tools" in Android Studio).' }
  Write-Host "Installing Android NDK $ndk (one-time, ~1 GB)..."
  (1..10 | ForEach-Object { 'y' }) | & $sdkm.FullName "--sdk_root=$sdk" "ndk;$ndk"
  if (-not (Test-Path "$sdk\ndk\$ndk\source.properties")) { throw "NDK $ndk did not install - see the error above." }
}

# ---- 5. run the app (emulator reaches your PC at 10.0.2.2:8000, already the app default) ----
flutter run -d $device
