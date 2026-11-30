# 顺手码 (HandyCode) — HarmonyOS NEXT 版 (`0.8.7`)

本目录包含 **顺手码 (HandyCode)** 的原生 **HarmonyOS NEXT (Stage 模型 / ArkTS + ArkWeb)** 工程，功能、安全边界、主题视觉与版本号（`0.8.7` / `versionCode 41` / `com.fairycrane.handycode`）与 Android 主线及 iOS 分支完全对齐。

## 核心特性对齐

1. **四大快递平台同屏流转（菜鸟 → 淘宝 → 拼多多 → 京东）**
   - 顶部平台图标与标题随手势位移联动过渡，右侧配备毛玻璃明暗主题切换开关（`ThemeToggle`）。
   - 底部液态玻璃导航栏（`LiquidGlassBar`）支持点按切换与横向滑动 Scrubbing（`SwitchMotion`）。
2. **100% 复用共享官方 Web 脚本（`harmony/sync-assets.mjs`）**
   - 自动同步 `app/src/main/assets/*` 中的全部 18 个 JS/HTML 资源及主题图标至 `entry/src/main/resources/rawfile/assets/`，通过 `tests/harmony-port.test.mjs` 强制校验字节级 SHA-256 一致性。
3. **ArkWeb 深度能力适配**
   - **淘宝**：已登录状态下通过 `onInterceptRequest` 在真实 `https://pages-fast.m.taobao.com` 同源下直接返回合并双卡片页（`taobao.html`），避免二次加载；若子框架触发登录/风控跳转自动回退官方入口；手机号管理、亲友号、手动加件使用内嵌副窗口（`multiWindowAccess` + `onWindowNew`）承载。
   - **拼多多**：通过 `javaScriptOnDocumentStart` 注入同源路由与局部刷新控制器，并在 `onInterceptRequest` 中结合 `PddBundleCache`（`pdd_bundles_v3`）对静态分块进行本地缓存与正则锚点补丁（`PddBundleAdapter`）；通过 `@kit.LocationKit` 原生地理编码响应 `__HANDYCODE_PDD_GEOCODE__:`。
   - **菜鸟**：共享淘宝 Cookie 会话，未登录时展示引导面板一键切回淘宝登录。
   - **京东**：上方官方身份码卡片（自适应高度 + 点击放大）+ 下方后台订单页取件码提取卡片，支持 `openapp.jdmobile://virtual` 一键跳转京东 App 查看物流。
4. **隐私与权限最小化**
   - 仅声明 `ohos.permission.INTERNET` 一项权限。
   - 退出单个平台时，通过 `SiteDataClearer` + `LogoutSites` 仅清除目标域名下的 Cookie 与 WebStorage，绝不波及其他已登录平台。
   - 身份码条形码在视口可见时自动通过 `window.setWindowBrightness(1.0)` 提亮屏幕，滑走或退后台立即恢复系统默认亮度。

## 本地测试与构建命令（Windows PowerShell）

```powershell
# 1. 运行全部共享脚本测试、资源哈希一致性校验与 ArkTS 本地单元测试（仅需 Node 24+）
powershell -ExecutionPolicy Bypass -File .\harmony\build-and-test.ps1

# 2. 首次下载并解压 HarmonyOS NEXT 6.1.1.280 命令行工具链（约 2.6 GB，支持断点续传）
powershell -ExecutionPolicy Bypass -File .\harmony\setup-local-sdk.ps1

# 3. 工具链就绪后再次运行，自动执行 ohpm install、hvigorw test (Hypium) 与 assembleHap
powershell -ExecutionPolicy Bypass -File .\harmony\build-and-test.ps1 -BuildMode release
```

## 真机调试安装说明

HarmonyOS NEXT 真机安装 `.hap` 需要华为开发者调试签名：

1. 使用 **DevEco Studio 5.0 / 6.0+** 打开 `harmony/` 目录。
2. 进入 `File -> Project Structure -> Signing Configs`，勾选 **Automatically generate signature** 并登录华为开发者账号完成自动签名。
3. 连接开启开发者模式的 HarmonyOS NEXT 手机，点击运行或执行：
   ```bash
   hvigorw --mode module -p product=default assembleHap
   hdc install entry/build/default/outputs/default/entry-default-signed.hap
   ```
