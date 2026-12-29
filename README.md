# 汇率通 · RateHub

HarmonyOS 原生汇率换算工具，支持手机、平板和折叠屏。应用包名 `com.yyxie.ratehub`，版本 1.0.0（1000000），最低 API 12，目标 API 20。

**全部功能免费，无需注册或登录。**

- 从 52 种货币中自选，输入一次金额即可同步换算。点按结果切换基准币种，查看各币种的报价日期和近 30 天或 90 天走势。
- 首次可拒绝联网。成功获取报价后，离线时可用缓存换算。数据源为 [Frankfurter](https://frankfurter.dev/) 和备用的 [ExchangeRate-API](https://www.exchangerate-api.com/)。
- 换算历史默认关闭。开启后本机最多保存最近 100 条记录，可查看、逐条删除或清空。
- “设置 → 界面皮肤”可选经典、液态玻璃、青瓷或暮霞，底部导航随皮肤变化。支持浅色、深色、跟随系统及中英文切换。
- 到价提醒在前台联网刷新成功后检查，通知在本机发送。关闭应用后不会持续检查。

汇率仅供估算。应用不提供外汇交易、资金兑换或投资建议。

## 开发和检查

在 DevEco Studio 中打开工程。PowerShell 中使用 DevEco Studio 配套的 Node、OHPM、Hvigor、JBR 和 HarmonyOS SDK。设置好 PATH、JAVA_HOME 和 DEVECO_SDK_HOME 后，在项目根目录执行下列命令。

```powershell
ohpm.bat install
node scripts/gen-legal.cjs --check
node --test (Get-ChildItem -Path tests -Filter '*.cjs' -File).FullName
hvigorw.bat --mode project -p product=default -p buildMode=release assembleApp --no-daemon
```

没有签名配置时产生的 `.app` 和 `.hap` 仅供检查。离线单测转译 ArkTS 逻辑，系统接口使用测试适配器。设置 `RATEHUB_FIXTURES` 后可校验已获取的报价样本，详见 [tests/rates.cjs](tests/rates.cjs)。

政策和协议的中英文源文位于 [docs/policy](docs/policy/)。修改后运行 `node scripts/gen-legal.cjs` 更新应用内文本及网页，再运行一致性检查并重新构建。图标源程序为 `scripts/gen-icon.js`，`docs/icon-candidates` 中的备选设计不参与构建。

## 发布资料

- [上线准备](docs/上线准备.md) · [备案与正式签名](docs/华为提审与备案.md) · [提审前检查](docs/上架指南.md)
- [设计和实测方法](docs/设计说明.md) · [声明网页与部署](docs/publish/部署说明.md)
- [中英文商店介绍](docs/publish/应用介绍.md) · [审核说明与隐私标签](docs/publish/审核说明.md)
