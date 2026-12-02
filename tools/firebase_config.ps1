<#
  Converts the google-services.json downloaded from the Firebase console into
  firebase.json, the build-time settings file CAT OS reads with
  --dart-define-from-file. firebase.json is git-ignored.

  Usage (PowerShell, from the project folder):
    .\tools\firebase_config.ps1 -GoogleServicesJson C:\path\to\google-services.json
#>
param(
  [Parameter(Mandatory = $true)][string]$GoogleServicesJson,
  [string]$Out = "firebase.json",
  [string]$PackageName = "com.suhailkhan.catos"
)

$ErrorActionPreference = "Stop"
$j = Get-Content -Raw -Path $GoogleServicesJson | ConvertFrom-Json

$client = $j.client | Where-Object {
  $_.client_info.android_client_info.package_name -eq $PackageName
} | Select-Object -First 1
if (-not $client) {
  throw "No Android app with package name '$PackageName' in $GoogleServicesJson. Register that exact package name in the Firebase console."
}

$web = $client.oauth_client | Where-Object { $_.client_type -eq 3 } | Select-Object -First 1
if (-not $web) {
  Write-Warning ("No web OAuth client (client_type 3) found. Google sign-in will be hidden. " +
    "Enable Google as a sign-in provider and add your SHA-1, then download google-services.json again.")
}

$cfg = [ordered]@{
  FIREBASE_API_KEY             = $client.api_key[0].current_key
  FIREBASE_APP_ID              = $client.client_info.mobilesdk_app_id
  FIREBASE_PROJECT_ID          = $j.project_info.project_id
  FIREBASE_MESSAGING_SENDER_ID = "$($j.project_info.project_number)"
  GOOGLE_WEB_CLIENT_ID         = $(if ($web) { $web.client_id } else { "" })
}

# UTF-8 *without* a byte-order mark: Flutter's JSON reader rejects a BOM.
$json = $cfg | ConvertTo-Json
[System.IO.File]::WriteAllText((Join-Path (Get-Location) $Out), $json, (New-Object System.Text.UTF8Encoding $false))
Write-Host "Wrote $Out for project '$($cfg.FIREBASE_PROJECT_ID)'."
