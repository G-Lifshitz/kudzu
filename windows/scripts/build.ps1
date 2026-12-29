# Builds Kudzu.exe and its tests into windows\build.
param([switch]$Test)
$ErrorActionPreference = "Stop"
$here = Split-Path $PSScriptRoot
$root = Split-Path $here
$out = Join-Path $here "build"
$obj = Join-Path $out "obj"
New-Item -ItemType Directory -Force $obj | Out-Null
$arch = if ($env:PROCESSOR_ARCHITECTURE -eq "ARM64") { "arm64" } else { "x64" }

function Run($exe) {
    & $exe @args
    if ($LASTEXITCODE) { throw "$exe failed" }
}

# Visual Studio's compiler, linker and Windows SDK.
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$vs = & $vswhere -latest -products * -property installationPath
cmd /c "`"$vs\VC\Auxiliary\Build\vcvarsall.bat`" $arch >nul && set" | ForEach-Object {
    $name, $value = $_ -split "=", 2
    if ($name) { Set-Item "env:$name" $value }
}

# The Mac app's own art. Only the part of IconShape.swift that loads a Mac's icons is left out.
$art = Join-Path $root "Sources\Kudzu"
$shape = Get-Content -Raw -Encoding UTF8 "$art\Art\IconShape.swift"
$cut = $shape.IndexOf("/// Loads icon shapes")
if ($cut -lt 0) { throw "IconShape.swift no longer looks as expected" }
$shape = $shape.Substring(0, $cut).Replace("import AppKit", "import CoreGraphics").Replace("import QuickLookThumbnailing", "import Foundation")
[IO.File]::WriteAllText("$obj\IconShape.swift", $shape)
$swift = @("$obj\IconShape.swift", "$art\Scenery.swift", "$art\Relic.swift")
$swift += (Get-ChildItem "$art\Art\*.swift" | Where-Object Name -notin "IconShape.swift", "FindPainter.swift", "WorldPainter.swift").FullName
$swift += (Get-ChildItem "$here\Canvas\*.swift", "$here\Art\*.swift").FullName

$flags = @("-O", "-wmo", "-swift-version", "5", "-static-stdlib")
# Our own small Foundation and CoreGraphics are found before anything else of that name.
foreach ($name in "Foundation", "CoreGraphics") {
    Run swiftc @flags -parse-as-library -static -emit-library -emit-module -module-name $name -I $obj -emit-module-path "$obj\$name.swiftmodule" -o "$obj\$name.lib" "$here\Shims\$name.swift"
}
Run swiftc @flags -parse-as-library -static -emit-library -module-name KudzuArt -I $obj -o "$obj\KudzuArt.lib" @swift

$cpp = @("/nologo", "/std:c++20", "/O1", "/GL", "/W4", "/WX", "/EHsc", "/MD", "/utf-8", "/permissive-", "/DUNICODE", "/D_UNICODE", "/D_WIN32_WINNT=0x0A00")
$libraries = @("$obj\KudzuArt.lib", "$obj\Foundation.lib", "user32.lib", "gdi32.lib", "shell32.lib", "ole32.lib", "oleaut32.lib", "shlwapi.lib", "advapi32.lib", "dwmapi.lib", "uuid.lib")
$runtime = Join-Path $env:SDKROOT "usr\lib\swift_static\windows"
Get-ChildItem $env:SDKROOT\usr\lib -Directory | ForEach-Object FullName
$link = @("/link", "/nologo", "/OPT:REF", "/OPT:ICF", "/LIBPATH:$runtime", "/LIBPATH:$runtime\$(if ($arch -eq 'arm64') { 'aarch64' } else { 'x86_64' })")

Push-Location "$here\App"
Run rc /nologo /fo "$obj\Kudzu.res" Kudzu.rc
Run cl @cpp "/Fo$obj\" "/Fe$out\Kudzu.exe" main.cpp Garden.cpp Desktop.cpp Sheet.cpp Ages.cpp "$obj\Kudzu.res" @libraries @link /SUBSYSTEM:WINDOWS /MANIFEST:NO
Pop-Location
if ($Test) {
    Push-Location "$here\Tests"
    Run cl @cpp "/Fo$obj\tests-" "/Fe$out\KudzuTests.exe" Tests.cpp ..\App\Ages.cpp @libraries @link /SUBSYSTEM:CONSOLE
    Pop-Location
    Run "$out\KudzuTests.exe"
}
Get-ChildItem $out -File | Format-Table Name, Length
Run dumpbin /nologo /dependents "$out\Kudzu.exe"
