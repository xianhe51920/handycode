# HarmonyOS NEXT 版本说明与安装指南 (`v0.8.7`)

## 1. 架构与版本信息

- **分支**：`codex/harmonyos-version`（独立于 Android `main` 与 iOS `codex/ios-version`）
- **应用包名**：`com.fairycrane.handycode`
- **版本号**：`0.8.7`（`versionCode: 41`）
- **兼容系统**：HarmonyOS NEXT 5.0.0 (API 12) 及以上，基于 HarmonyOS 6 (`6.1.1.280`) 工具链构建
- **权限声明**：仅 `ohos.permission.INTERNET`

## 2. 产物获取

每次推送到 `codex/harmonyos-version` 或手动触发 `HarmonyOS NEXT Build and Tests` 工作流后，GitHub Actions 会自动生成以下构建产物（Artifact 名称：`handycode-harmonyos-0.8.7`）：

- `HandyCode-0.8.7-harmonyos-unsigned.hap`（及对应 `.sha256`）
- `HandyCode-0.8.7-harmonyos-unsigned.app`（及对应 `.sha256`）

## 3. 真机签名与安装方式

由于 HarmonyOS NEXT 系统强制要求所有 `.hap` 包携带与真机 UDID 绑定的调试证书（或上架签名），未签名 `.hap` 可按以下任一方式签名安装：

### 方式 A：使用 DevEco Studio 自动签名（推荐个人自签）

1. 打开 **DevEco Studio**，选择 `Open` 打开仓库中的 `harmony/` 目录。
2. 连接已开启**开发者选项**与**USB 调试**的 HarmonyOS NEXT 手机。
3. 打开菜单 `File -> Project Structure -> Signing Configs`：
   - 勾选 **Automatically generate signature**
   - 登录华为开发者账号，点击 `Apply` / `OK`
4. 点击顶部运行按钮 `Run 'entry'` 即可一键安装运行。

### 方式 B：使用命令行 `hap-sign-tool.jar` 对预编译未签名 HAP 签名

若已有 `.p12` 密钥库、`.cer` 调试证书与 `.p7b` Profile 文件，可直接对 CI 产出的 `HandyCode-0.8.7-harmonyos-unsigned.hap` 签名并安装：

```bash
java -jar "$DEVECO_SDK_HOME/default/openharmony/toolchains/lib/hap-sign-tool.jar" sign-app \
  -keyAlias "debugKey" \
  -signAlg "SHA256withECDSA" \
  -mode "localSign" \
  -appCertFile "debug.cer" \
  -profileFile "debug.p7b" \
  -inFile "HandyCode-0.8.7-harmonyos-unsigned.hap" \
  -keystoreFile "debug.p12" \
  -outFile "HandyCode-0.8.7-harmonyos-signed.hap" \
  -keyPwd "<KEY_PWD>" \
  -keystorePwd "<KEYSTORE_PWD>"

hdc install HandyCode-0.8.7-harmonyos-signed.hap
```
