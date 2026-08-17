# AGC 认证服务配置指南（账号注册/登录功能）

> 「汇率通」的账号系统基于华为 **AppGallery Connect（AGC）认证服务**，无需自建服务器。
> 不配置也能编译运行——只是登录页会提示"AGC 认证服务未配置"，汇率换算等核心功能不受影响。

## 一、依赖与配置位置（工程内已就绪）

| 项 | 位置 | 状态 |
|---|---|---|
| SDK 依赖 | `entry/oh-package.json5` → `"@hw-agconnect/auth": "^1.0.5"` | ✅ 已配置（仅此一个包，无需 core、无需 hvigor 插件） |
| 初始化代码 | `entry/src/main/ets/services/AuthService.ets`（`EntryAbility.onCreate` 中调用 `AuthService.init`） | ✅ 已实现 |
| 配置文件 | `AppScope/resources/rawfile/agconnect-services.json`（本地，**已被 .gitignore 忽略**） | ⚠️ 需替换为真实文件；仓库内模板见 `agconnect-services.example.json` |

## 二、控制台操作步骤（约 10 分钟）

### 1. 注册并登录 AGC

1. 打开 [AppGallery Connect 控制台](https://developer.huawei.com/consumer/cn/service/josp/agc/index.html)，用华为账号登录（未注册先去 [开发者联盟](https://developer.huawei.com/consumer/cn/) 免费注册并完成实名认证）。
2. 进入「**我的项目**」，点击「**添加项目**」，项目名称随意（如 `RateHub`）。

### 2. 添加 HarmonyOS 应用

1. 在项目中点击「**添加应用**」，平台选 **HarmonyOS**。
2. **包名（bundleName）必须与 `AppScope/app.json5` 中一致**：`com.yyxie.ratehub`（你改过 bundleName 就用改后的值，两处必须完全一致、大小写敏感）。
3. 应用分类选「工具」。

### 3. 启用认证服务

1. 左侧菜单「**构建**」→「**认证服务**」→ 点击「**立即开通**」（免费）。
2. 进入认证服务（入口在「**构建**」或「**云开发(Serverless)**」菜单下，不同时期控制台略有差异）→「**认证方式**」页签 → 找到「**邮箱**」→ 点击「**启用**」，开启「**邮箱地址+密码**」与「**邮箱验证码**」。
3. （可选）在「密码策略」里保持默认或按需调整。

### 4. 下载配置文件

1. 「**项目设置**」→「**常规设置**」（或应用信息页）→ 找到 **agconnect-services.json** 下载入口。
2. 将下载的文件放到：**`AppScope/resources/rawfile/agconnect-services.json`**（若该文件不存在，可先复制仓库内的 `agconnect-services.example.json` 改名）。此文件含密钥，已被 `.gitignore` 忽略，**请勿提交到公开仓库**。
3. 重新 Build 一次即可。此时 App 内「我的 → 立即登录」即可正常注册/登录。

## 三、验证清单

- [ ] `AppScope/resources/rawfile/agconnect-services.json` 为真实文件（`client_id` 非 PLACEHOLDER）
- [ ] 文件中 `package_name` 与 `AppScope/app.json5` 的 `bundleName` 一致
- [ ] 认证服务已开通且「邮箱」认证方式已启用（使用华为账号登录需再启用「华为账号」认证方式）
- [ ] 真机运行：注册 → 收验证码 → 自动登录 → 退出 → 重新登录 → 注销，全流程可用

## 四、邮箱验证码流程说明（已内置在登录页）

AGC 要求邮箱注册前必须验证邮箱所有权，流程如下（`pages/Login.ets` 已实现）：

```
注册模式 → 输入邮箱 → 点「发送验证码」
  → AuthService.sendVerifyCode(email)   // auth.requestVerifyCode({action: REGISTER_LOGIN, verifyCodeType:{kind:'email'}})
  → 60 秒倒计时，邮箱收到 6 位验证码
  → 输入验证码 + 密码 → 注册
  → AuthService.register(email, pwd, code)   // auth.createUser({kind:'email', email, password, verifyCode})
  → 注册成功自动登录，返回「我的」页显示邮箱
```

关键 API（官方文档 [邮箱登录认证（ArkTS）](https://developer.huawei.com/consumer/cn/doc/AppGallery-connect-Guides/agc-auth-harmonyos-arkts-login-email-0000001679886157)）：

```ts
import auth from '@hw-agconnect/auth';
import { VerifyCodeAction } from '@hw-agconnect/auth';

// 初始化（AuthService.init 中，需读取 rawfile 配置）
auth.init(context, agconnectServicesJson);

// 发送验证码
auth.requestVerifyCode({
  action: VerifyCodeAction.REGISTER_LOGIN,
  lang: 'zh_CN',
  sendInterval: 60,
  verifyCodeType: { email: 'user@example.com', kind: 'email' },
});

// 注册（成功后自动登录）
auth.createUser({ kind: 'email', email, password, verifyCode });

// 登录
auth.signIn({ autoCreateUser: true, credentialInfo: { kind: 'email', email, password } });

// 当前用户 / 退出 / 注销
auth.getCurrentUser().then(user => user?.getEmail());
auth.signOut();
auth.deleteUser(); // 服务器侧删除账号（「我的」页注销入口已接入）
```

## 五、常见问题

**Q：构建时报 `@hw-agconnect/auth` 找不到？**
DevEco Studio 首次打开工程需联网同步 ohpm 依赖（Sync 按钮）。若内网代理问题，可在 DevEco 设置 ohpm 镜像。

**Q：登录提示"操作失败，请检查邮箱密码或网络"？**
依次排查：① 配置文件是否已替换且包名一致；② 认证服务是否开通、邮箱认证是否启用；③ 网络能否访问 AGC（真机需联网）；④ 查看 DevEco Log 中 `[Auth]` 前缀日志的具体错误码。

**Q：想接手机号登录/第三方登录？**
认证服务里启用对应方式即可；SDK 接口在 [认证服务 API 文档](https://developer.huawei.com/consumer/cn/doc/AppGallery-connect-Guides/agc-auth-harmonyos-arkts-login-phone-0000001679886281) 中，参照 `AuthService.ets` 的模式加封装即可。

**Q：注销账号后端数据真的删除了吗？**
`auth.deleteUser()` 在 AGC 服务器侧删除用户信息并清除本地缓存，符合《个人信息保护法》注销要求（≤15 个工作日、删除关联信息）。
⚠️ `deleteUser` 属**敏感操作**，AGC 要求 5 分钟内登录过，否则会失败。工程已内置处理：注销前先弹窗要求输入密码，调用 `user.userReauthenticate({credentialInfo:{kind:'email',...}})` 重认证后再执行注销（见 `AuthService.deleteAccount`）。

**Q：ohpm 安装 `@hw-agconnect/auth` 报 NOTFOUND？**
在 DevEco Studio → Settings → Ohpm 中配置华为官方 ohpm 源（`https://ohpm.openharmony.cn/ohpm/` 或华为镜像），重新 Sync。

**Q：登录报 203817986？**
该错误码表示 Refresh Token 已失效，属正常安全机制：让用户退出后重新登录即可，无需特殊处理。

**Q：选择数据处理位置（Region）有什么注意？**
开通认证服务时选择的**数据处理位置**（CN/DE/RU/SG）与你的 AGC 站点（中国区/海外区）账号体系对应；下载的 `agconnect-services.json` 与所选区域绑定，换区域需重新下载配置。中国区用户默认选 CN 即可。
