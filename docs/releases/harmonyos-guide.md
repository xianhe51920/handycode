# 顺手码 (HandyCode) 鸿蒙版 0.8.7 — 全版本安装与长效续签指南

> **下载包说明**：本页提供两个原生 HarmonyOS NEXT 构建产物：
> - **`HandyCode-0.8.7-harmonyos-unsigned.hap`**：个人侧载 / 自签名直装包（适合下方 **方案 A / 方案 B**，绝大多数用户只下这一个即可）。
> - **`HandyCode-0.8.7-harmonyos-unsigned-app.zip`**（解压后为 `.app`）：华为 AppGallery Connect 内部测试 / 上架分发包（适合下方 **方案 C** 永久免续签方案）。

---

## 一眼选路线：先看你的华为系统版本

```text
你的华为手机 / 平板系统版本是？
  ├─ HarmonyOS 4.2 / 4.3 及更早版本（兼容安卓底层）
  │    └─ 无需使用本页 .hap 包！直接去主 Release 下载 Android 版 .apk 安装即可（永久有效）
  │
  └─ HarmonyOS NEXT 5.0 / 6.0+（纯血鸿蒙，已移除安卓底层）
       ├─ 【方案 A：小白调试助手】（最推荐 · 支持首次激活后在手机本机无线安装与续签，类似 iOS SideStore）
       ├─ 【方案 B：鸿蒙安装助手 Windows 单文件】（最简单 · 电脑双击拖入 .hap 一键自动签名直装）
       ├─ 【方案 C：AGC 内部测试 Release 分发】（一劳永逸 · 发布证书签名，装完永久有效、最多 100 台设备免电脑直装）
       └─ 【方案 D：卓易通容器装 Android 版 .apk】（零门槛兜底 · 免电脑免签名，但在容器内运行）
```

---

## 必看：决定「管 14 天」还是「管半年～永久」的关键一步

> [!IMPORTANT]
> **强烈建议先花 2 分钟完成免费的「华为开发者个人实名认证」再签名！**
> 华为不像苹果需要交 688 元/年年费，**个人开发者实名认证完全免费**：
> - **未实名普通华为账号**：签发的调试证书有效期仅 **14 天**（每两周就要重签一次）。
> - **已免费个人实名的华为账号**：调试签名一次可管 **180 天（半年）～ 1 年**；若采用【方案 C】的发布证书内测分发，**装上后永久有效，再也不用续签**。

### 首次准备两步（方案 A / B 通用，仅首次需要）

1. **免费个人开发者实名（2 分钟）**：
   浏览器打开 [华为开发者联盟官网](https://developer.huawei.com/consumer/cn/) → 右上角登录你的华为账号 → 进入「管理中心 / 实名认证」→ 选择 **个人开发者**（身份证或银行卡认证秒过，完全免费）。
2. **手机开启开发者调试模式**：
   - 打开手机 **设置 → 关于本机**，连续点击 **「软件版本 / 版本号」7 次**，输入锁屏密码开启开发者模式；
   - 返回 **设置 → 系统 → 开发者选项**，打开 **「USB 调试」**（如果想脱离数据线，顺便打开下方的 **「无线调试」**）。

---

## 方案 A：小白调试助手 `auto-installer`（最推荐 · 后续可手机本机免电脑续签）

- **适合人群**：希望像 iOS 的 SideStore 一样，首次配置好后，后续升级或半年到期时**直接在鸿蒙手机本机连 Wi‑Fi 一键自签续期、不再需要电脑**的用户。
- **有效时长**：实名账号 **180 天～1 年** / 次（未实名 14 天）。
- **操作步骤**：
  1. 在电脑（Windows / macOS / Linux）或另一台安卓手机上，前往开源仓库 [likuai2010/auto-installer Releases](https://github.com/likuai2010/auto-installer/releases) 下载对应平台的 **小白调试助手**，同时可把它的鸿蒙手机端安装包（`next` 版）和本页的 **`HandyCode-0.8.7-harmonyos-unsigned.hap`** 一并下载好；
  2. 鸿蒙手机通过数据线连接电脑（或在同一 Wi‑Fi 下开启「开发者选项 → 无线调试」查看 IP 与端口连接），手机弹窗点击 **「允许调试」**；
  3. 打开电脑端 **小白调试助手**，按提示登录你已实名的华为账号；
  4. 选择 **`HandyCode-0.8.7-harmonyos-unsigned.hap`** 点击安装——工具会自动读取你手机的 UDID、在你的华为账号下自动生成对应的调试 Profile、完成重签名并装入手机；
  5. **（可选进阶：解锁手机本机无线自签）** 顺手用电脑端把小白调试助手自身的鸿蒙版也装进手机。以后每半年到期或顺手码发新版时，只需在手机连 Wi‑Fi 状态下打开「无线调试」，直接在手机上的小白调试助手里选择新 `.hap` 即可本机重签覆盖安装，**全程不再需要电脑**。

---

## 方案 B：Windows 绿色单文件一键直装（`鸿蒙安装助手` · 上手最快）

- **适合人群**：手边有 Windows 10/11 电脑，不想装 Java 或大型开发工具，想 1 分钟直接拖进去装好的用户。
- **有效时长**：实名账号 **180 天～1 年** / 次（未实名 14 天）。
- **操作步骤**：
  1. 电脑下载开源工具 [amw1933/hap-installer Releases](https://github.com/amw1933/hap-installer/releases) 解压，并下载本页的 **`HandyCode-0.8.7-harmonyos-unsigned.hap`**；
  2. 手机开启「USB 调试」用数据线连上电脑，手机屏幕弹窗勾选允许；
  3. 双击运行 **`鸿蒙安装助手.exe`**：
     - 点击 **「连接检测」** 确认识别到你的手机；
     - 点击 **「华为账号登录」** 在内置窗口登录你已实名的华为账号；
     - 将 **`HandyCode-0.8.7-harmonyos-unsigned.hap`** 直接拖进窗口，点击 **「① 签名并安装」**；
  4. 工具会自动完成调试证书检查、设备 UDID 注册、Profile 创建、重签名与自动安装启动。

> [!TIP]
> **后续升级 / 半年到期如何保留登录状态？**
> 只要每次升级或到期重签时**继续使用同一种工具**（它们使用的是同一套签名密钥身份），直接**覆盖安装（切勿先卸载旧版）**，应用内的淘宝、菜鸟、拼多多、京东登录态与主题偏好都会 100% 保留！

---

## 方案 C：AGC「内部测试 / 指定设备分发」（一劳永逸 · 装完永久不过期）

- **适合人群**：追求极致省心（**装一次永久有效，连半年一次的重签都省掉**），或者你自己开发维护、想直接发链接给家人/群友（最多 100 台设备）直接从华为应用市场下载安装，无需对方连电脑。
- **核心原理**：使用华为 3 年有效期的 **Release 发布证书** 对 `.app` 包签名并上传到华为 AppGallery Connect（AGC）后台的「内部测试 / 指定设备发布」通道（免公开上架审核与备案）。**即使 3 年后发布证书本身到期，已安装在手机上的 App 也依然永久正常使用。**

### 步骤 1：本地一键生成你专属的私有密钥（`.p12` + `.csr`）

无需安装几个 GB 的 DevEco Studio，只要电脑有 JDK 17/21，在仓库根目录打开 PowerShell 运行我们内置的签名脚本：

```powershell
powershell -ExecutionPolicy Bypass -File .\harmony\sign-package.ps1 `
  -Action InitKey `
  -Password "你的自定义密码(至少8位含字母数字)"
```

执行后会在 `signing/` 目录生成两个文件：
- `handycode.p12`：你的私有签名密钥库（**请永久妥善备份**，以后发新版覆盖升级全靠它）；
- `handycode.csr`：证书签名请求文件（下一步上传给华为后台换取正式证书）。

### 步骤 2：在华为 AGC 后台换取 Release 发布证书与 Profile

1. 登录 [华为 AppGallery Connect 后台](https://developer.huawei.com/consumer/cn/service/josp/agc/index.html)；
2. 进入 **「证书、APP ID 和 Profile」**：
   - **左侧「证书」→ 新增证书**：类型选择 **「发布证书」**，上传刚才生成的 `handycode.csr`，下载得到 `handycode.cer` 放入 `signing/` 目录；
   - **左侧「设备」→ 添加设备**：填入你手机的 UDID（连电脑执行 `hdc shell bm get --udid` 或用上面小白调试助手复制即可）；
   - **左侧「APP ID」→ 新建**：创建 HarmonyOS NEXT 应用，包名填写 `com.fairycrane.handycode`（若提示包名已被占用，可填你自己的后缀如 `com.fairycrane.handycode.你的名字`，并在工程 `harmony/AppScope/app.json5` 同步修改 `bundleName`）；
   - **左侧「Profile」→ 添加**：选择刚才的应用，类型选择 **「发布」**（或内部测试对应的分发 Profile），关联刚才的发布证书并勾选你的设备，下载得到 `handycode.p7b` 放入 `signing/` 目录。

### 步骤 3：签名 `.app`（支持本地一键签，也支持 GitHub Actions 云端自动签）

- **方式 3A：本地命令行一键签名**
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\harmony\sign-package.ps1 `
    -Action Sign `
    -InFile .\dist\HandyCode-0.8.7-harmonyos-unsigned.app `
    -Password "你的自定义密码"
  ```
  即可得到已签名的 `HandyCode-0.8.7-harmonyos-signed.app`（同理把 `-InFile` 换成 `.hap` 加上 `-Install` 即可直接签 `.hap` 并装入手机）。

- **方式 3B：GitHub Actions 云端全自动签名（免本地下载 2.6 GB 鸿蒙 SDK）**
  如果你 Fork 了本仓库（或你是仓库所有者），只需在 GitHub 仓库 `Settings → Secrets and variables → Actions` 配置以下 6 个 Secret，以后每次推送或手动点 `Run workflow` 都会**自动产出已签名的 `.hap` 和 `.app`**：

  | Secret 名称 | 内容说明 |
  | :--- | :--- |
  | `HMOS_P12_BASE64` | `handycode.p12` 的 Base64 编码字符串（PowerShell：`[Convert]::ToBase64String([IO.File]::ReadAllBytes("signing\handycode.p12"))`） |
  | `HMOS_CER_BASE64` | `handycode.cer` 的 Base64 编码字符串 |
  | `HMOS_P7B_BASE64` | `handycode.p7b` 的 Base64 编码字符串 |
  | `HMOS_KEY_ALIAS` | 密钥别名（默认 `handycode`） |
  | `HMOS_KEY_PWD` | 密钥密码 |
  | `HMOS_KEYSTORE_PWD` | 密钥库密码（与上面一致即可） |
  | `HMOS_BUNDLE_NAME` | *(可选)* 若你在 AGC 使用了自定义包名，填入后云端编译时会自动替换包名再签名 |

### 步骤 4：上传 AGC 开启内部测试

在 AGC 进入你的应用 → **「分发 → 版本信息 → 开放式测试 / 指定设备发布」**，上传 `HandyCode-0.8.7-harmonyos-signed.app` 并添加你的华为账号到测试用户名单。手机点击测试邀请链接即可从华为应用市场直接安装，**永久有效、免续签**。

---

## 方案 D：通过「卓易通」直接装 Android 版 `.apk`（完全免电脑零门槛）

如果你手边没有电脑、也完全不想碰开发者选项：
1. 打开纯血鸿蒙手机自带的 **华为应用市场**，搜索并安装官方兼容层 **「卓易通」**；
2. 下载本仓库主 Release 中的 Android 版 **`HandyCode-0.8.7.apk`**，通过卓易通打开安装即可永久使用。
*(注：卓易通运行在虚拟容器内，完全可用，但启动速度、底部液态玻璃手势阻尼和条形码自动提亮体验不如原生鸿蒙 `.hap` 版。)*

---

## 常见问题排查（FAQ）

| 现象 / 报错码 | 原因 | 解决方法 |
| :--- | :--- | :--- |
| 安装报错 **`9568347` / 签名校验失败** | `.hap` 未签名，或 Profile 未包含当前这台手机的 UDID | 使用【方案 A / B】登录自己的华为账号重新对 `unsigned.hap` 签名后再装 |
| 覆盖升级报错 **`9568320` / 签名不一致** | 上次安装用的签名工具密钥（如自己建的 `.p12`）与本次用的工具内置密钥不同 | 固定使用同一种签名工具覆盖安装；若必须换工具，先卸载旧版再装新版 |
| 自签工具提示 **「包名已被占用」** | 华为 AGC 要求全局包名唯一，`com.fairycrane.handycode` 已被其他账号注册 | 在小白调试助手 / 鸿蒙安装助手中开启「自定义/随机包名后缀」，或在 Fork 仓库配置 `HMOS_BUNDLE_NAME` |
| 用了 14 天提示 **「应用已过期」** | 签名时登录的华为账号未做个人开发者实名认证 | 去华为开发者联盟完成**免费个人实名认证**，删除过期旧证书后重新签名覆盖安装，有效期即变为 **180 天～1 年** |
