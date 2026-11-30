param(
  [ValidateSet("InitKey", "Sign")]
  [string]$Action = "Sign",
  [string]$InFile = "",
  [string]$OutFile = "",
  [string]$KeystoreFile = ".\signing\handycode.p12",
  [string]$CsrFile = ".\signing\handycode.csr",
  [string]$CertFile = ".\signing\handycode.cer",
  [string]$ProfileFile = ".\signing\handycode.p7b",
  [string]$KeyAlias = "handycode",
  [string]$Password = "",
  [string]$SdkRoot = "E:\AIWorkSpace\antigravity\workspace\harmonyos-sdk",
  [switch]$Install
)

$ErrorActionPreference = "Stop"

function Resolve-JavaExe {
  if ($env:JAVA_HOME -and (Test-Path (Join-Path $env:JAVA_HOME "bin\java.exe"))) {
    return (Join-Path $env:JAVA_HOME "bin\java.exe")
  }
  if (Test-Path "D:\developer\jdk21\bin\java.exe") {
    return "D:\developer\jdk21\bin\java.exe"
  }
  $cmd = Get-Command java.exe -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  throw "未找到 java.exe，请安装 JDK 17/21 或设置 JAVA_HOME。"
}

function Resolve-KeytoolExe {
  $javaExe = Resolve-JavaExe
  $candidate = Join-Path (Split-Path -Parent $javaExe) "keytool.exe"
  if (Test-Path $candidate) { return $candidate }
  $cmd = Get-Command keytool.exe -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  throw "未找到 keytool.exe，请安装完整 JDK 17/21。"
}

function Resolve-HapSignJar {
  $candidates = @(
    (Join-Path $SdkRoot "command-line-tools\sdk\default\openharmony\toolchains\lib\hap-sign-tool.jar"),
    (Join-Path $SdkRoot "command-line-tools\sdk\OpenHarmony\toolchains\lib\hap-sign-tool.jar")
  )
  if ($env:DEVECO_SDK_HOME) {
    $candidates = @(
      (Join-Path $env:DEVECO_SDK_HOME "default\openharmony\toolchains\lib\hap-sign-tool.jar"),
      (Join-Path $env:DEVECO_SDK_HOME "OpenHarmony\toolchains\lib\hap-sign-tool.jar")
    ) + $candidates
  }
  foreach ($c in $candidates) {
    if (Test-Path $c) { return $c }
  }
  return $null
}

if (-not $Password -or $Password.Length -lt 8) {
  throw "请通过 -Password 指定至少 8 位包含字母与数字的密钥密码（例如 -Password 'HandyCode123'）。"
}

if ($Action -eq "InitKey") {
  $keyDir = Split-Path -Parent $KeystoreFile
  if ($keyDir) { New-Item -ItemType Directory -Force -Path $keyDir | Out-Null }
  if (Test-Path $KeystoreFile) {
    throw "密钥库已存在：$KeystoreFile 。请妥善保管已有 .p12，避免覆盖导致后续无法覆盖升级！"
  }

  $jar = Resolve-HapSignJar
  if ($jar) {
    $javaExe = Resolve-JavaExe
    & $javaExe -jar $jar generate-keypair `
      -keyAlias $KeyAlias `
      -keyAlg "ECC" `
      -keySize "NIST-P-256" `
      -keystoreFile $KeystoreFile `
      -keyPwd $Password `
      -keystorePwd $Password
    if ($LASTEXITCODE -ne 0) { throw "generate-keypair 失败" }

    & $javaExe -jar $jar generate-csr `
      -keyAlias $KeyAlias `
      -signAlg "SHA256withECDSA" `
      -subject "C=CN,O=HandyCode,OU=Mobile,CN=HandyCode" `
      -keystoreFile $KeystoreFile `
      -outFile $CsrFile `
      -keyPwd $Password `
      -keystorePwd $Password
    if ($LASTEXITCODE -ne 0) { throw "generate-csr 失败" }
  } else {
    $keytool = Resolve-KeytoolExe
    & $keytool -genkeypair `
      -alias $KeyAlias `
      -keyalg EC `
      -groupname secp256r1 `
      -sigalg SHA256withECDSA `
      -dname "CN=HandyCode, OU=Mobile, O=HandyCode, C=CN" `
      -keystore $KeystoreFile `
      -storetype PKCS12 `
      -storepass $Password `
      -keypass $Password `
      -validity 9125
    if ($LASTEXITCODE -ne 0) { throw "keytool 生成 .p12 失败" }

    & $keytool -certreq `
      -alias $KeyAlias `
      -sigalg SHA256withECDSA `
      -keystore $KeystoreFile `
      -storetype PKCS12 `
      -storepass $Password `
      -keypass $Password `
      -file $CsrFile
    if ($LASTEXITCODE -ne 0) { throw "keytool 生成 .csr 失败" }
  }

  Write-Host "已成功生成私有密钥与证书请求文件："
  Write-Host "  1. 私钥库 (请永久备份): $KeystoreFile"
  Write-Host "  2. 证书请求 (上传至华为 AGC 后台换取 .cer): $CsrFile"
  exit 0
}

# Action == Sign
if (-not $InFile -or -not (Test-Path $InFile)) {
  throw "请通过 -InFile 指定待签名的 .hap 或 .app 文件路径。"
}
foreach ($reqFile in @($KeystoreFile, $CertFile, $ProfileFile)) {
  if (-not (Test-Path $reqFile)) {
    throw "缺少签名材料文件：$reqFile"
  }
}
$jar = Resolve-HapSignJar
if (-not $jar) {
  throw "未找到 hap-sign-tool.jar，请先执行 .\harmony\setup-local-sdk.ps1 或配置 DEVECO_SDK_HOME。"
}
if (-not $OutFile) {
  $ext = [System.IO.Path]::GetExtension($InFile)
  $base = $InFile.Substring(0, $InFile.Length - $ext.Length) -replace '-unsigned$', ''
  $OutFile = "${base}-signed${ext}"
}

$javaExe = Resolve-JavaExe
& $javaExe -jar $jar sign-app `
  -mode "localSign" `
  -keyAlias $KeyAlias `
  -signAlg "SHA256withECDSA" `
  -appCertFile $CertFile `
  -profileFile $ProfileFile `
  -inFile $InFile `
  -keystoreFile $KeystoreFile `
  -outFile $OutFile `
  -keyPwd $Password `
  -keystorePwd $Password
if ($LASTEXITCODE -ne 0) { throw "sign-app 签名失败" }

Write-Host "签名完成：$OutFile"

if ($Install -and $OutFile.EndsWith(".hap")) {
  $hdcCandidates = @(
    (Join-Path $SdkRoot "command-line-tools\sdk\default\openharmony\toolchains\hdc.exe"),
    "hdc.exe"
  )
  $hdc = $hdcCandidates | Where-Object { (Test-Path $_) -or (Get-Command $_ -ErrorAction SilentlyContinue) } | Select-Object -First 1
  if (-not $hdc) { throw "未找到 hdc.exe，无法自动安装。" }
  & $hdc install $OutFile
}
