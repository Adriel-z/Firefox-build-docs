$BuildScript = "c:\Users\[USER]\CodeBuddy\20260724142515\run_mach_build.bat"
$OutputFile = "c:\Users\[USER]\CodeBuddy\20260724142515\build_output.txt"
$LogFile = "c:\Users\[USER]\CodeBuddy\20260724142515\build_launch_log.txt"

$p = Start-Process -FilePath "cmd.exe" -ArgumentList "/c", "`"$BuildScript`"", ">", "`"$OutputFile`"", "2>&1" -NoNewWindow -WindowStyle Hidden -PassThru

"Build started: " + (Get-Date -Format "yyyy-MM-dd HH:mm:ss") + "  PID: " + $p.Id | Out-File -FilePath $LogFile -Encoding ASCII
