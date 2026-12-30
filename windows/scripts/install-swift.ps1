# Installs the Swift compiler on a build machine. Only needed to build, never to run Kudzu.
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
$version = "6.4.4"
$kind = if ($env:PROCESSOR_ARCHITECTURE -eq "ARM64") { "windows10-arm64" } else { "windows10" }
$file = Join-Path $env:RUNNER_TEMP "swift.exe"
curl.exe -fsSL --retry 3 -o $file "https://download.swift.org/swift-$version-release/$kind/swift-$version-RELEASE/swift-$version-RELEASE-$kind.exe"
if ($LASTEXITCODE) { throw "Download failed" }
$signed = Get-AuthenticodeSignature $file
if ($signed.Status -ne "Valid") { throw "The Swift installer's signature is $($signed.Status)" }
"Signed by $($signed.SignerCertificate.Subject)"
$p = Start-Process $file -ArgumentList "/quiet", "/norestart", "/log", (Join-Path $env:RUNNER_TEMP "swift.log") -Wait -PassThru
if ($p.ExitCode -notin 0, 3010) { throw "The Swift installer said $($p.ExitCode)" }
# What the installer added to the environment, for the steps that follow.
$path = ([Environment]::GetEnvironmentVariable("Path", "User") + ";" + [Environment]::GetEnvironmentVariable("Path", "Machine")) -split ";"
$path | Where-Object { $_ -match "Swift" } | Select-Object -Unique | Tee-Object -Append $env:GITHUB_PATH
$sdk = [Environment]::GetEnvironmentVariable("SDKROOT", "User"); if (!$sdk) { $sdk = [Environment]::GetEnvironmentVariable("SDKROOT", "Machine") }
"SDKROOT=$sdk" | Tee-Object -Append $env:GITHUB_ENV
