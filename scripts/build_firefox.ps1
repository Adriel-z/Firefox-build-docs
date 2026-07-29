# Firefox 154.0b3 build script
# Run in background to avoid timeout issues

$log = "c:\Users\[USER]\CodeBuddy\20260724142515\build_output.txt"
$source = "c:\Users\[USER]\CodeBuddy\20260724142515\firefox-source"
$batch = "c:\Users\[USER]\CodeBuddy\20260724142515\run_mach_build.bat"

# Write start time
$startTime = Get-Date
"Build started at: $startTime" | Out-File $log -Encoding utf8

# Set environment
$env:MOZILLABUILD = "C:\mozilla-build"
$env:PATH = "C:\mozilla-build\msys2\usr\bin;C:\mozilla-build\bin;C:\mozilla-build\python3;C:\Program Files\LLVM\bin;C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Tools\MSVC\14.44.35207\bin\Hostx64\x64;C:\Users\[USER]\.cargo\bin;$env:PATH"
$env:VCINSTALLDIR = "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC"
$env:VSINSTALLDIR = "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools"
$env:MOZ_WINDOWS_APP_SDK_DIR = "c:\Users\[USER]\CodeBuddy\20260724142515\firefox-source\winappsdk_stub"
$env:MOZ_WINDOWS_RS_DIR = "c:\Users\[USER]\CodeBuddy\20260724142515\windows-rs\windows-0.62.2"

Set-Location $source

Write-Host "Running: python mach build" -ForegroundColor Green
Write-Host "Output redirected to: $log" -ForegroundColor Yellow
Write-Host "Use 'tail -f' on that file to monitor progress." -ForegroundColor Yellow

python mach build 2>&1 | Add-Content $log -Encoding utf8
$exitCode = $LASTEXITCODE

$endTime = Get-Date
$duration = $endTime - $startTime
"Build finished at: $endTime (duration: $($duration.ToString()))" | Out-File $log -Encoding utf8 -Append
"Exit code: $exitCode" | Out-File $log -Encoding utf8 -Append
Write-Host "Build exit code: $exitCode" -ForegroundColor $(if ($exitCode -eq 0) { 'Green' } else { 'Red' })
exit $exitCode
