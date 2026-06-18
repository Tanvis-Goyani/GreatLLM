# Wraps `flutter build` and strips the harmless flutter_soloud web-asset
# "Skipping assets entry" warning. This app is mobile-only (Android/iOS), so the
# plugin's web-scoped assets are never needed and the Flutter SDK warning about
# skipping them is pure noise. There is no SDK flag to suppress just that line,
# so we filter it from the output here. Non-interactive => filtering is lossless.
#
# Usage: powershell -File tool/build.ps1 apk --debug   (any `flutter build` args pass through)
#
# The warning is written to stderr; on Windows PowerShell 5.1 `2>&1` wraps stderr
# lines in ErrorRecords, so we coerce each item to a string ("$_") before matching
# and do NOT set ErrorActionPreference=Stop (that would abort on native stderr).
$skip = 'Skipping assets entry |Configured platforms:|Target platform:'
& flutter build @args 2>&1 | ForEach-Object { "$_" } | Where-Object { $_ -notmatch $skip }
exit $LASTEXITCODE
