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
    $start = Get-Date
    & $exe @args
    if ($LASTEXITCODE) { throw ("{0} failed with {1} (0x{1:X8})" -f $exe, $LASTEXITCODE) }
    Write-Host ("{0} took {1:N1} s" -f (Split-Path -Leaf $exe), ((Get-Date) - $start).TotalSeconds)
}

# Visual Studio's compiler, linker and Windows SDK.
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$vs = & $vswhere -latest -products * -property installationPath
cmd /c "`"$vs\VC\Auxiliary\Build\vcvarsall.bat`" $arch >nul && set" | ForEach-Object {
    $name, $value = $_ -split "=", 2
    if ($name) { Set-Item "env:$name" $value }
}

# The quick part first, so that mistakes show soon.
$cpp = @("/nologo", "/std:c++20", "/O1", "/GL", "/W4", "/WX", "/wd4458", "/EHsc", "/MD", "/utf-8", "/permissive-", "/DUNICODE", "/D_UNICODE", "/D_WIN32_WINNT=0x0A00")
Push-Location "$here\App"
Run rc /nologo /fo "$obj\Kudzu.res" Kudzu.rc
Run cl @cpp /c "/Fo$obj\" main.cpp Garden.cpp Desktop.cpp Sheet.cpp Ages.cpp
if ($Test) { Run cl @cpp /c "/Fo$obj\" ..\Tests\Tests.cpp }
Pop-Location

# The Mac app's own art. Two files also hold things that only make sense on a Mac, so only a part of each is used.
$art = Join-Path $root "Sources\Kudzu"
function Part($file, $marker, [switch]$After) {
    $text = [IO.File]::ReadAllText("$art\$file")
    $cut = $text.IndexOf($marker)
    if ($cut -lt 0) { throw "$file no longer looks as expected" }
    $text = if ($After) { "import Foundation`n`n" + $text.Substring($cut) } else { $text.Substring(0, $cut).Replace("import AppKit", "import CoreGraphics").Replace("import QuickLookThumbnailing", "import Foundation") }
    $to = Join-Path $obj (Split-Path -Leaf $file)
    [IO.File]::WriteAllText($to, $text)
    $to
}
$swift = @((Part "Art\IconShape.swift" "/// Loads icon shapes"), (Part "Scenery.swift" "/// What's drawn." -After), "$art\Relic.swift")
$swift += (Get-ChildItem "$art\Art\*.swift" | Where-Object Name -notin "IconShape.swift", "FindPainter.swift", "VistaPainter.swift", "WorldPainter.swift").FullName
$swift += (Get-ChildItem "$here\Canvas\*.swift", "$here\Art\*.swift").FullName

$flags = @("-O", "-wmo", "-swift-version", "5", "-static-stdlib")
# Our own small Foundation and CoreGraphics are found before anything else of that name.
foreach ($name in "Foundation", "CoreGraphics") {
    Run swiftc @flags -parse-as-library -static -emit-library -emit-module -module-name $name -I $obj -emit-module-path "$obj\$name.swiftmodule" -o "$obj\$name.lib" "$here\Shims\$name.swift"
}
Run swiftc @flags -parse-as-library -static -emit-library -module-name KudzuArt -I $obj -o "$obj\KudzuArt.lib" @swift

$libraries = @("$obj\KudzuArt.lib", "$obj\Foundation.lib", "user32.lib", "gdi32.lib", "shell32.lib", "ole32.lib", "oleaut32.lib", "shlwapi.lib", "advapi32.lib", "dwmapi.lib", "shcore.lib", "uuid.lib")
$runtime = Join-Path $env:SDKROOT "usr\lib\swift_static\windows"
$paths = @("/LIBPATH:$runtime", "/LIBPATH:$runtime\$(if ($arch -eq 'arm64') { 'aarch64' } else { 'x86_64' })")

# Swift's runtime finds the program's types through this. swiftc would add it, but it's the C++ side that links.
# The one with a T is for a runtime that's linked in, like ours.
$cpu = if ($arch -eq "arm64") { "aarch64" } else { "x86_64" }
$found = (Get-ChildItem (Join-Path $env:SDKROOT "usr\lib") -Recurse -Filter "swiftrt*.obj").FullName | Where-Object { $_ -match $cpu }
$found | Out-Host
$swiftrt = @($found | Where-Object { $_ -match "swiftrtT" }) + @($found) | Select-Object -First 1
if (!$swiftrt) { Get-ChildItem $runtime -Recurse | ForEach-Object FullName | Out-Host; throw "No swiftrt.obj" }

$objects = "main", "Garden", "Desktop", "Sheet", "Ages" | ForEach-Object { "$obj\$_.obj" }
Run link /nologo /LTCG /OPT:REF /OPT:ICF @paths @objects "$obj\Kudzu.res" $swiftrt @libraries /SUBSYSTEM:WINDOWS /MANIFEST:NO "/OUT:$out\Kudzu.exe"
if ($Test) {
    Run link /nologo /LTCG @paths "$obj\Tests.obj" "$obj\Ages.obj" $swiftrt @libraries /SUBSYSTEM:CONSOLE "/OUT:$out\KudzuTests.exe"
    Run "$out\KudzuTests.exe"
}
$needs = dumpbin /nologo /dependents "$out\Kudzu.exe" | Where-Object { $_ -match "^\s+\S+\.dll$" } | ForEach-Object Trim
"Needs: $($needs -join ', ')"
# Swift's runtime needs Visual C++'s. Microsoft allows putting these files next to a program, so nobody has to install it.
$beside = $needs | Where-Object { $_ -match "^(MSVCP|VCRUNTIME)" }
$redist = Get-ChildItem "$vs\VC\Redist\MSVC\*\$arch\Microsoft.VC*.CRT" -Directory | Select-Object -Last 1
$beside | ForEach-Object { Copy-Item (Join-Path $redist $_) $out }
if ($needs -match "swift|Foundation") { throw "Kudzu.exe needs something that doesn't come with it" }
Compress-Archive -Force (@("$out\Kudzu.exe") + @($beside | ForEach-Object { "$out\$_" })) "$obj\Kudzu.zip"
Get-ChildItem $out -File | Format-Table Name, Length
"Download: {0:N1} MB" -f ((Get-Item "$obj\Kudzu.zip").Length / 1MB)
