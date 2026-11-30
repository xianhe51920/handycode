param(
  [string]$SdkRoot = "E:\AIWorkSpace\antigravity\workspace\harmonyos-sdk",
  [string]$Version = "6.1.1.280"
)

$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Force -Path $SdkRoot | Out-Null
$cliBin = Join-Path $SdkRoot "command-line-tools\bin"

if (Test-Path (Join-Path $cliBin "hvigorw.bat")) {
  Write-Host "HarmonyOS Command Line Tools already installed at: $cliBin"
  exit 0
}

Push-Location $SdkRoot
try {
  $baseUrl = "https://github.com/ErBWs/ohos-sdk/releases/download/$Version"
  foreach ($part in @("ohos-sdk-windows-amd64.zip.sha256", "ohos-sdk-windows-amd64.zip.aa", "ohos-sdk-windows-amd64.zip.ab")) {
    Write-Host "Downloading $part (resumable HTTP/1.1)..."
    curl.exe -L --http1.1 -C - --retry 30 --retry-delay 3 -o $part "$baseUrl/$part"
    if ($LASTEXITCODE -ne 0) { throw "Failed downloading $part" }
  }

  Write-Host "Combining split archives..."
  cmd /c "copy /b ohos-sdk-windows-amd64.zip.aa + ohos-sdk-windows-amd64.zip.ab ohos-sdk-windows-amd64.zip"
  $expected = ((Get-Content "ohos-sdk-windows-amd64.zip.sha256" -Raw).Trim() -split '\s+')[0].ToLowerInvariant()
  $actual = (Get-FileHash "ohos-sdk-windows-amd64.zip" -Algorithm SHA256).Hash.ToLowerInvariant()
  if ($expected -ne $actual) {
    throw "SHA-256 mismatch: expected $expected, got $actual"
  }

  Write-Host "Extracting command-line-tools..."
  tar -xf "ohos-sdk-windows-amd64.zip"
  Remove-Item "ohos-sdk-windows-amd64.zip*" -Force
  Write-Host "HarmonyOS Command Line Tools $Version ready at $cliBin"
} finally {
  Pop-Location
}
