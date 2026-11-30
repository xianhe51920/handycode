param(
  [string]$SdkRoot = "E:\AIWorkSpace\antigravity\workspace\harmonyos-sdk",
  [ValidateSet("debug", "release")]
  [string]$BuildMode = "release"
)

$ErrorActionPreference = "Stop"
$harmonyDir = $PSScriptRoot
$repoRoot = Split-Path -Parent $harmonyDir

Write-Host "==> 1. Syncing shared web assets & icons..."
node (Join-Path $harmonyDir "sync-assets.mjs")

Write-Host "==> 2. Running shared JS/DOM & HarmonyOS parity tests..."
Get-ChildItem (Join-Path $repoRoot "tests\*.test.mjs") | ForEach-Object {
  node $_.FullName
  if ($LASTEXITCODE -ne 0) { throw "Test failed: $($_.Name)" }
}

Write-Host "==> 3. Running local ArkTS unit test specs..."
node (Join-Path $harmonyDir "run-local-unit-tests.mjs")
if ($LASTEXITCODE -ne 0) { throw "ArkTS unit tests failed" }

$cliRoot = Join-Path $SdkRoot "command-line-tools"
$hvigorBat = Join-Path $cliRoot "bin\hvigorw.bat"
if (-not (Test-Path $hvigorBat)) {
  Write-Warning "HarmonyOS Command Line Tools not yet extracted at $cliRoot. Run .\setup-local-sdk.ps1 first to execute hvigorw HAP packaging."
  exit 0
}

$env:DEVECO_SDK_HOME = Join-Path $cliRoot "sdk"
$env:PATH = "$(Join-Path $cliRoot 'bin');$(Join-Path $cliRoot 'tool\node');$env:PATH"
if (-not $env:JAVA_HOME -and (Test-Path "D:\developer\jdk21")) {
  $env:JAVA_HOME = "D:\developer\jdk21"
}

Push-Location $harmonyDir
try {
  Write-Host "==> 4. Installing ohpm packages..."
  & (Join-Path $cliRoot "bin\ohpm.bat") install --all

  Write-Host "==> 5. Running Hypium tests via hvigorw..."
  & $hvigorBat test -p module=entry --no-daemon

  Write-Host "==> 6. Building HarmonyOS NEXT HAP ($BuildMode)..."
  & $hvigorBat --mode module -p product=default -p buildMode=$BuildMode assembleHap --no-daemon
} finally {
  Pop-Location
}
