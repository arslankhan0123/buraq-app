# Run once (PowerShell):  powershell -ExecutionPolicy Bypass -File D:\Projects\buraq-app\install_flutter.ps1
# Installs the Flutter SDK (git clone, stable) to C:\src\flutter, adds it to PATH,
# points it at the Android SDK installed by Android Studio and prepares this project.
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
  throw 'git is not installed or not on PATH. Install Git for Windows first.'
}

$flutter = 'C:\src\flutter'
if (-not (Test-Path "$flutter\bin\flutter.bat")) {
  New-Item -ItemType Directory -Force 'C:\src' | Out-Null
  git clone https://github.com/flutter/flutter.git -b stable $flutter
}

$bin = "$flutter\bin"
$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
if ($userPath -notlike "*$bin*") {
  [Environment]::SetEnvironmentVariable('Path', "$userPath;$bin", 'User')
  Write-Host "Added $bin to your user PATH (new terminals will see it)."
}
$env:Path += ";$bin"

$sdk = "$env:LOCALAPPDATA\Android\Sdk"
flutter config --android-sdk $sdk
flutter config --no-analytics | Out-Null

# Creates android/ + ios/ folders, adds permissions, runs flutter pub get
& "$PSScriptRoot\setup.ps1"

flutter doctor -v
Write-Host "`nDone. Tell Claude 'flutter install ho gaya'."
