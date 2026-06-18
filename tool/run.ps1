# Wraps `flutter run` and strips the harmless flutter_soloud web-asset
# "Skipping assets entry" warning (see tool/build.ps1 for the why).
#
# Caveat: piping `flutter run` makes Flutter see a non-TTY stdout, so ANSI colors
# and progress spinners render less prettily. Hot-reload keypresses (r/R/q) still
# work because stdin is not redirected. If you want full interactive/colored
# output, run `flutter run` directly and ignore the (harmless) warning.
#
# Usage: powershell -File tool/run.ps1            (any `flutter run` args pass through)
#
# stderr lines are coerced to strings ("$_") before matching because Windows
# PowerShell 5.1 wraps native stderr in ErrorRecords under `2>&1`.
$skip = 'Skipping assets entry |Configured platforms:|Target platform:'
& flutter run @args 2>&1 | ForEach-Object { "$_" } | Where-Object { $_ -notmatch $skip }
exit $LASTEXITCODE
