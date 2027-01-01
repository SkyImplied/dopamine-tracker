<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="./icons/logo_3d_dark.png">
    <source media="(prefers-color-scheme: light)" srcset="./icons/logo_3d_light.png">
    <img src="./icons/logo_3d_light.png" alt="FlyMe 图标" width="112">
  </picture>
  <h1>FlyMe · 清醒</h1>
  <p>一款私密、克制且认真设计的 iPhone 自律记录工具。</p>
  <p>
    <img src="https://img.shields.io/badge/platform-iOS%2026%2B-lightgrey?logo=apple" alt="平台 iOS 26+">
    <img src="https://img.shields.io/badge/built%20with-SwiftUI-F05138?logo=swift&logoColor=white" alt="使用 SwiftUI 构建">
    <img src="https://img.shields.io/badge/interface-Liquid%20Glass-8B5CF6" alt="Liquid Glass 界面">
    <img src="https://img.shields.io/badge/data-local%20first-22C55E" alt="本地优先数据">
  </p>
  <p>
    <a href="README.md">English</a> | 简体中文
  </p>
</div>

FlyMe（清醒）帮助用户觉察行为、理解自己的节奏，并记录每一次更主动的选择。软件以平静克制的 Liquid Glass 界面，整合快速记录、自律指数、陪伴伙伴、趋势与自律地图、历史日历、主屏幕小组件、本地通知提醒、好友榜单以及可选的 AI 助手与云同步。

## 下载与自动刷新签名

前往 [GitHub Release](https://github.com/SkyImplied/dopamine-tracker/releases/latest) 可获取：

- 最新构建的 **清醒无签名 IPA**（包含 iPhone 主应用与 `FlyMeWidgets` 主屏幕小组件），可使用 AltStore、SideStore、Sideloadly 或「iPhone编译助手」以自己的 Apple ID 签名安装；
- **iPhone编译助手 macOS 版**（ZIP 与 DMG，见 [v3.1 Release](https://github.com/SkyImplied/dopamine-tracker/releases/tag/v3.1)）及本仓库完整源代码。

推荐通过源代码长期使用：先在 Xcode 中登录自己的 Apple ID，并让 iPhone 与 Mac 完成配对；打开 iPhone编译助手，选择本仓库的源代码文件夹，再选择“仅 iPhone”。开启自动刷新和菜单栏后台运行后，只要 Mac 与 iPhone 可以连接，助手就会按设定周期重新构建、刷新开发签名，并通过 Wi-Fi 安装清醒。

免费 Apple ID 的开发签名通常约 7 天后到期。编译助手不会绕过 Apple 的签名规则，而是在 Mac、Xcode 账号和 iPhone 可用时定期续签，从而让个人设备上的清醒可以长期持续使用。完整设置方法见 [iPhone编译助手说明](docs/FlyMe编译助手.md)。

## 界面预览

### 首页与陪伴伙伴

<p align="center">
  <img src="./photos/home-ai-entry.png" alt="FlyMe 首页与陪伴伙伴" width="44%">
  <img src="./photos/companion-shop.png" alt="FlyMe 陪伴商店与投喂互动" width="44%">
</p>

首页集中呈现当前自律指数、较昨日变化与近 7 天节律条、快速记录与 AI 助手入口、连续稳定天数与转移率卡片、今日记录，以及底部陪伴伙伴。通过日常稳态保持与成功转移可积累专注点数，在陪伴商店兑换点心投喂、解锁新互动与角色语音。

### 快速记录与指数洞察

<p align="center">
  <img src="./photos/quick-checkin.png" alt="FlyMe 快速记录面板" width="44%">
  <img src="./photos/score-details.png" alt="自律指数详情与计分说明" width="44%">
</p>

快速记录面板将六类事件按「觉察」与「行为」清晰分组，自慰记录支持进一步选择细分类型。点击首页自律指数即可查看完整拆解：包含 68 基础分、连续稳定加成、欲望与转移加减项、起飞与诱因评估，以及四个状态区间与详细计分逻辑说明。

### 趋势分析与历史日历

<p align="center">
  <img src="./photos/trends.png" alt="趋势概览、自律曲线与记录趋势" width="44%">
  <img src="./photos/history.png" alt="历史日历与记录管理" width="44%">
</p>

趋势页提供近 7 天、30 天、半年与 1 年视角，展示区间均分、总记录数与转移率、独立自律曲线、多指标对比折线图，以及基于 Apple 地图的本机「自律地图」。历史页支持按月、半年、年回看日历，按指标筛选每天记录，并支持补记与批量管理。

### AI 助手与模型配置

<p align="center">
  <img src="./photos/ai-assisted-checkin.png" alt="AI 助手对话与节奏复盘" width="44%">
  <img src="./photos/ai-settings.png" alt="统一 AI 模型配置界面" width="44%">
</p>

AI 助手支持一键请求趋势复盘、低压力建议或自然语言辅助补记（所有待补记条目均需确认后才会写入本机）。AI 模型设置统一管理「助手」与「陪伴」两套模型配置，支持硅基流动、DeepSeek 等 OpenAI 兼容服务，API Key 仅保存在本机 Keychain，是否附带分类明细完全由用户决定。

### 通知提醒与系统设置

<p align="center">
  <img src="./photos/notifications.png" alt="本地通知提醒设置与实时预览" width="44%">
  <img src="./photos/settings.png" alt="FlyMe 设置界面" width="44%">
</p>

通知提醒支持实时文案预览、切换口吻（简洁数据 / 伙伴口吻）与敏感词模式（跟随低调 / 低调 / 直白），提供准点自律日报、智能高发时段防护、里程碑节点、周报与动态欲望回访。设置页集中管理云同步、昵称、AI 模型、通知、浅色/深色外观、低调显示、触感音效与手动备份。

## 核心功能

### 快速记录与自律指数

- **六类行为与觉察记录**：支持记录欲望来袭、成功转移、自慰（含细分类型）、房事、看黄与遗精；支持首页即时记录与历史页补记，每次记录配有全屏动效、轻柔音效与触感反馈。
- **科学透明的评分模型**：基于 68 基础分，结合连续稳定加成（最高 +14）、近 14 天指数衰减的成功转移加分与未化解欲望扣分（完成转移即可抵消并加分）、以及节律和诱因评估，并划分稳定前行、节奏良好、正在调整、需要关怀四个区间。
- **日变化与趋势追踪**：首页直接显示较昨日分数变化与近 7 天节律条，点击即可查看完整分项明细与计分逻辑说明。

### 陪伴伙伴与商店

- **互动陪伴**：首页常驻陪伴伙伴（如小莓等），支持日常打招呼、对话聊天、欲望来袭时的呼吸冷静陪伴，以及记录后的即时反馈与语音互动。
- **专注点数与商店**：通过成功转移、连续稳定与每日问候积累专注点数，可在「陪伴商店」购买茶点与便当投喂提升好感度，并支持切换与自定义伙伴。

### 本地通知提醒

- **风格与隐私可控**：支持「简洁数据」与「伙伴口吻」两种文案风格，敏感词支持「跟随低调 / 低调 / 直白」三档控制，并在设置页提供晚报与回访实时预览及测试推送。
- **准点与智能防护**：支持每晚自律日报、高发时段防护（可按近 30 天记录自动推断智能时段，或手动指定固定时间）、3 / 7 / 14 / 30 天节点里程碑、伙伴早安问候与每周日自律周报。
- **动态事件回访**：记录欲望来袭后按 10 / 15 / 20 / 30 分钟延迟回访，支持通知内一键「已稳住 · 记为成功转移」；密集波动后自动安排安抚与 48 小时恢复期达成提醒，并在夜间静默时段自动延后。

### 趋势分析、自律地图与历史回看

- **多维趋势**：支持 7 天 / 30 天 / 半年 / 1 年切换，展示区间均分、总记录数、转移率、独立自律曲线与六项指标对比折线图。
- **本机自律地图**：开启地点记录后，「记录此刻」会在本机保存打卡位置，在趋势页通过 Apple 地图按指标筛选并切换全览、附近、城市与区域视角。
- **日历与批量管理**：支持月 / 半年 / 年视图回看历史记录、按指标过滤、补记过往记录以及多选批量删除。

### 主屏幕小组件

首次使用时打开一次清醒，再长按 iPhone 主屏幕添加「清醒」的「自律概览」。小、中、大三种尺寸都会显示自律指数，分别可添加 1、2、3 项指标。

长按小组件并选择「编辑小组件」，可切换本周或本月统计，查看各项次数及距上次记录的天数。每个小组件可单独选择「跟随 App」「低调显示」或「显示完整名称」。低调显示以「私密 A」等代号代替敏感指标名称。

从源码签名安装时，请在 Xcode 的 **Signing & Capabilities** 中为 `FlyMe` 和 `FlyMeWidgets` 使用同一个开发团队，并确认两个目标的描述文件均包含 `group.com.skyimplied.FlyMe` App Group。

### 云同步与好友榜单

- **多设备云同步**：支持通过 Google 账号在 iPhone 间自动同步打卡记录，支持导入未登录时的本机记录，同时完整保留手动 JSON 导出与恢复。
- **好友与排行榜**：支持通过邮箱搜索添加好友、自定义头像与昵称，查看「自律榜」与月度「起飞榜」，两个榜单均提供独立开关控制是否参与展示。
- 自建安装包如需启用云端能力，可按 [Firebase 配置说明](docs/Firebase.md) 进行配置。

### AI 助手

- 请求趋势总结、节奏复盘与低压力的下一步建议
- 使用自然语言描述过去发生的事件，并在写入前逐条确认 AI 建议记录
- 支持多会话管理、历史对话回看与删除
- 统一配置助手与陪伴模型，支持硅基流动、DeepSeek 或其他 OpenAI 兼容接口，API Key 仅存本机 Keychain

### 隐私与个性化

- **本地优先**：默认所有记录与地点数据仅保存在本机
- **全局低调显示**：开启后在首页、趋势、历史、指数详情、小组件、通知与 AI 上下文中自动隐藏敏感名称
- **外观与反馈**：支持跟随系统、浅色与深色三种外观模式，支持独立开关触感反馈与记录音效，并配有浅色/深色专属应用图标

## 本地编译助手

仓库内置原生 macOS 可视化编译助手，可选择 IPA 或源代码文件夹、选择“仅 iPhone”，支持菜单栏静默运行，并在设备可连接时定时自动签名安装；同时保留命令行模式。详见 [iPhone编译助手说明](docs/FlyMe编译助手.md)。

## 视觉设计

- 使用原生 SwiftUI 为 iOS 26 构建
- 采用 Liquid Glass、朦胧极光色彩与克制的空间层次
- 包含自然的页面转场、滚动动效与图表切换动画
- 全面适配浅色与深色模式，专注于 iPhone 竖屏使用体验
