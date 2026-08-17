# 汇率通 (RateHub) · HarmonyOS NEXT 汇率换算 App

> 纯血鸿蒙 · ArkTS + ArkUI · **多国汇率同步换算 / 自定义币种 / 实时汇率 / 账号系统 / 浅色·深色·跟随系统主题 / 液态玻璃质感**

输入一个金额（如 `1` 美元），同时看到人民币、韩元、日元等所有**你自己挑选的货币**的等值结果；点任意结果行即可把它切换为基准货币。

![平台](https://img.shields.io/badge/platform-HarmonyOS%20NEXT-blue) ![语言](https://img.shields.io/badge/lang-ArkTS-orange)

---

## 一、功能一览

| 功能 | 说明 |
|---|---|
| 💱 多国同步换算 | 一个基准金额，同时换算为全部已选货币（示例：1 美元 ⇄ 人民币/韩元/日元…） |
| 🌍 自定义币种 | 内置约 50 种货币（含 TWD/VND/AED 等），搜索添加/移除，偏好持久化 |
| ⚡ 实时汇率 | frankfurter.dev v2（主源）+ open.er-api.com（备源）自动降级，本地缓存离线兜底 |
| 👤 账号系统 | 华为 AGC 认证服务：邮箱注册 / 登录 + **华为账号一键登录（HUAWEI ID）** / 退出 / **注销账号**（满足合规） |
| 🎨 主题设置 | 浅色 / 深色 / **跟随系统** 三选一，即点即生效、重启保持 |
| 🌐 语言切换 | 简体中文 / English / 跟随系统，选择 English 全界面即时切换英文 |
| 🧊 液态玻璃 | `COMPONENT_ULTRA_THICK` 系统材质模糊 + 玻璃高光 + 渐变描边 + 柔和投影 |
| 🔄 自动刷新 | 间隔可选 15/30/60/180/360 分钟，随时手动下拉刷新 |
| 📈 历史走势图 | 点换算结果行的 📈 看近 30 天汇率走势（高级功能·免费体验期开放） |
| 🔔 汇率到价提醒 | 设置目标汇率，涨到/跌到自动通知（高级功能·免费体验期开放） |
| 👑 高级版框架 | 预留 VIP 订阅框架（需企业资质开通华为 IAP 后启用），当前全部免费 |

## 二、环境要求

| 工具 | 版本 |
|---|---|
| DevEco Studio | **6.0.0** 及以上（API 20）；5.0.x 也可用（见下文兼容说明） |
| HarmonyOS SDK | API 12+（工程 compatibleSdkVersion 为 5.0.0(12)，可安装到 HarmonyOS 5.0 以上机型） |
| 华为开发者账号 | 免费注册（[developer.huawei.com](https://developer.huawei.com)），用于 AGC 与真机签名 |

> **DevEco Studio 5.0.x 兼容说明**：本工程 `modelVersion` 为 `6.0.0`。若你安装的是 5.0.x，请把以下三处改为对应版本（映射表见 `docs/设计说明.md` 或 [官方对照](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-hvigor-set-options)）：
> - `hvigor/hvigor-config.json5` → `"modelVersion": "5.0.x"`
> - `oh-package.json5` → `"modelVersion": "5.0.x"`
> - `build-profile.json5` → `"compatibleSdkVersion": "5.0.x(1N)"`、`"targetSdkVersion": "5.0.x(1N)"`

## 三、快速开始

### 1. 打开工程

DevEco Studio → **File → Open** → 选择本目录 `ratehub/`，等待 hvigor 自动同步（首次需联网下载依赖）。

### 2. 配置签名（跑真机必做）

**File → Project Structure → Signing Configs → 勾选 Automatically generate certificate**，登录华为账号后自动生成调试证书；或手动上传 `.p7b/.cer/.p12`。

### 3. 配置 AGC 认证服务（账号登录功能必做）

不配置也能编译运行（汇率换算功能完全可用），只是登录页会提示"未配置 AGC"。步骤见 **[docs/AGC配置指南.md](docs/AGC配置指南.md)**，核心两步：

1. [AGC 控制台](https://developer.huawei.com/consumer/cn/service/josp/agc/index.html) 创建项目与 HarmonyOS 应用（`bundleName` 必须与本工程 `AppScope/app.json5` 中一致），启用**认证服务 → 邮箱认证**；
2. 下载 `agconnect-services.json` 放入 `AppScope/resources/rawfile/`（仓库内模板为 `agconnect-services.example.json`；真实文件含密钥，已被 `.gitignore` 忽略）。

### 4. 运行

- **模拟器**（无真机首选）：DevEco 自带 HarmonyOS 模拟器直接 Run，网络/AGC 登录都可测；
- 真机：开发者模式开启 USB 调试后 Run；
- **AGC 云调试**：无真机时上传 .hap 到 AGC 云调试远程真机测试（每天免费 360 分钟，可截图做商店素材），见 [docs/上架指南.md](docs/上架指南.md) 3.6 节。

> 图标：玻璃汇率盘（蓝紫渐变 + ⇄ 兑换双箭头）。用 `node scripts/gen-icon.js` 可重新生成三套候选，`node scripts/gen-icon.js --apply arrows` 一键应用。

## 四、上架 AppGallery

完整流程（个人开发者**免费**、无需金融牌照、含 App 备案/隐私政策/注销要求/签名发布/常见驳回清单）见：

- 📋 **[docs/上架指南.md](docs/上架指南.md)**
- 📜 **[docs/隐私政策模板.md](docs/隐私政策模板.md)**（开发者信息已填好）
- 🌐 **[docs/publish/privacy-policy.html](docs/publish/privacy-policy.html)** 与 **[docs/publish/user-agreement.html](docs/publish/user-agreement.html)**：可直接部署的静态 HTML 页面（部署步骤见 [docs/publish/部署说明.md](docs/publish/部署说明.md)）

## 五、工程结构

```
ratehub/
├── AppScope/app.json5                # bundleName / 版本 / 图标
├── entry/src/main/
│   ├── module.json5                  # Ability 声明、INTERNET 权限
│   ├── ets/
│   │   ├── entryability/EntryAbility.ets   # 主题初始化 + AGC 初始化
│   │   ├── pages/Index.ets                 # 主界面（换算/币种/设置/我的）
│   │   ├── pages/Login.ets                 # 登录/注册
│   │   ├── common/Constants.ets            # 存储键、数据源、常量
│   │   ├── common/LegalText.ets            # 内置隐私政策/用户协议全文
│   │   ├── model/Currency.ets              # 50 种货币 + 金额格式化
│   │   ├── services/RateService.ets        # 汇率拉取/降级/缓存/换算
│   │   ├── services/SettingsService.ets    # preferences 封装 + AppStorage 键
│   │   ├── services/ThemeService.ets       # 浅色/深色/跟随系统
│   │   ├── services/LanguageService.ets     # 简体中文/English/跟随系统
│   │   ├── services/AuthService.ets        # AGC 认证封装
│   │   └── components/                     # GlassCard、四个 Tab
│   └── resources/                  # base=浅色+中文 / dark=深色 / en_US=英文
├── scripts/gen-icon.js              # 图标生成（纯 Node）
└── docs/                            # 设计说明 / AGC 配置 / 上架指南 / 隐私政策模板
```

## 六、FAQ

**Q：汇率是"真·实时"吗？**
免费公开源为每日更新的官方参考汇率（ECB 等），对日常换算足够。需要分钟级实时可换 fixer.io 等付费源——`RateService.fetchLatest()` 是唯一改动点，其余代码零改动。

**Q：为什么登录是可选的？**
换算功能不登录即可用；登录用于账号体系（注册/登录/退出/注销）。可选登录也更利于应用市场审核通过。

**Q：切换语言后立即生效吗？**
选择「简体中文/English」立即生效（`i18n.System.setAppPreferredLanguage`）；选择「跟随系统」按系统机制在下次启动后生效。

**Q：换币种后结果不更新？**
所有状态通过 AppStorage 响应式联动；基准货币切换、金额输入、币种增删、汇率刷新都会即时重算。

## 七、免责声明

本应用汇率数据来自公开接口，仅供日常参考，不构成任何投资建议；实际交易请以银行或正规金融机构牌价为准。
