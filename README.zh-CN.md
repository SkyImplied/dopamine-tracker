<div align="center">
  <img src="./icons/logo_dark.png" alt="FlyMe 图标" width="112">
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

FlyMe 帮助用户觉察行为、理解自己的节奏，并记录每一次更主动的选择。软件以平静克制的 Liquid Glass 界面，整合快速记录、历史回看、趋势分析与可选的 AI 助手。

## 下载与自动刷新签名

最新 [GitHub Release](https://github.com/SkyImplied/dopamine-tracker/releases/latest) 同时提供：

- **iPhone编译助手 macOS 版**（ZIP 与 DMG）；
- 最新构建的 **清醒无签名 IPA**，可使用自己的 Apple ID 签名；
- 包含 iPhone App 与小组件的完整源代码。

推荐通过源代码长期使用：先在 Xcode 中登录自己的 Apple ID，并让 iPhone 与 Mac 完成配对；打开 iPhone编译助手，选择本仓库的源代码文件夹，再选择“仅 iPhone”。开启自动刷新和菜单栏后台运行后，只要 Mac 与 iPhone 可以连接，助手就会按设定周期重新构建、刷新开发签名，并通过 Wi-Fi 安装清醒。

免费 Apple ID 的开发签名通常约 7 天后到期。编译助手不会绕过 Apple 的签名规则，而是在 Mac、Xcode 账号和 iPhone 可用时定期续签，从而让个人设备上的清醒可以长期持续使用。完整设置方法见 [iPhone编译助手说明](docs/FlyMe编译助手.md)。

## 主屏幕小组件

首次使用时打开一次清醒，再长按 iPhone 主屏幕添加「清醒」的「自律概览」。小、中、大三种尺寸都会显示自律指数，分别可添加 1、2、3 项指标。

长按小组件并选择「编辑小组件」，可切换本周或本月统计，查看各项次数及距上次记录的天数。每个小组件可单独选择「跟随 App」「低调显示」或「显示完整名称」。低调显示以「私密 A」等代号代替敏感指标名称。

从源码签名安装时，请在 Xcode 的 **Signing & Capabilities** 中为 `FlyMe` 和 `FlyMeWidgets` 使用同一个开发团队，并确认两个目标的描述文件均包含 `group.com.skyimplied.FlyMe` App Group。

## 界面预览

### 首页与 AI 助手

<p align="center">
  <img src="./photos/home-ai-entry.png" alt="包含 AI 助手入口的 FlyMe 首页" width="45%">
  <img src="./photos/ai-assisted-checkin.png" alt="AI 辅助补记确认界面" width="45%">
</p>

首页集中展示当前自律指数、最近记录、快速记录与 AI 助手入口。AI 助手可以总结趋势、给出下一步建议，并将自然语言描述转换成始终需要用户确认的待补记记录。

### 快速记录与 AI 配置

<p align="center">
  <img src="./photos/quick-checkin.png" alt="FlyMe 快速记录界面" width="45%">
  <img src="./photos/ai-settings.png" alt="FlyMe AI 服务设置" width="45%">
</p>

快速记录界面将六类事件收纳在一个专注、清晰的面板中。AI 服务由用户自行配置，API Key 保存在本机 Keychain，是否发送详细分类统计也由用户决定。

### 趋势与指数洞察

<p align="center">
  <img src="./photos/trends.png" alt="指标趋势与范围选择" width="45%">
  <img src="./photos/score-details.png" alt="自律指数计算详情" width="45%">
</p>

可以对比所选行为指标、查看独立得分趋势，并打开指数说明了解当前分数的完整计算方式。

### 历史与设置

<p align="center">
  <img src="./photos/history.png" alt="最近 35 天指标矩阵与日期回看" width="45%">
  <img src="./photos/settings.png" alt="FlyMe 设置界面" width="45%">
</p>

历史页面结合可切换的 35 天指标矩阵、日历回看与记录管理；设置页面集中管理隐私、反馈偏好、手动备份和低调显示。

## Google 登录与云同步

支持通过 Google 账号在 iPhone 间自动同步打卡记录。自建安装包可按 [Firebase 配置说明](docs/Firebase.md) 启用。

## AI 助手

- 请求趋势总结与低压力的下一步建议
- 使用自然语言描述过去发生的事件，并在写入前确认 AI 建议记录
- 创建独立对话、回看历史对话并删除不需要的对话
- 配置硅基流动、DeepSeek 或其他 OpenAI 兼容接口
- API Key 仅保存在本机 Keychain，并可选择是否发送详细分类次数

## 快速记录

- 支持记录欲望来袭、成功转移、自慰、房事、看黄和遗精六类事件
- 可以从首页记录此刻，也可以在历史页面补记过去发生的记录
- 每次记录完成后展示独立的全屏成功动效，并播放轻柔音效与触感反馈
- AI 辅助补记始终需要确认后才会写入本机

## 自律指数

- 在首页持续查看根据记录变化的自律指数
- 指数按天汇总近 14 天记录。起飞节奏规律且频率适中时加分，间隔过短或一周内过密时扣分。明显超频的影响高于单次看黄。
- 看黄记录同日重复的影响逐次减小。较早记录的影响会逐渐淡出。
- 成功转移帮助恢复指数。欲望来袭、房事和遗精只用于回顾，稳定节奏天数独立展示。
- 点击指数即可查看完整的计算逻辑与评分说明
- 通过独立的得分趋势图观察长期变化

## 趋势与统计

- 趋势页顶部的「自律地图」使用 Apple 地图。开启地点记录后，「记录此刻」会把地点保存在本机，可按指标筛选并切换全览、附近、城市和区域视角。
- 在同一张趋势图中对比六项指标的发生次数
- 自由勾选需要同时展示的指标
- 支持近一周、近一个月、近半年与近一年范围切换
- 查看不同记录类型的数量分布与整体记录情况

## 历史回看

- 使用中文日期选择器回看过去记录
- 查看任意日期下的完整记录
- 在最近 35 天矩阵中切换六项指标，直观看到每天的发生频率
- 补记过去记录时同样展示完整成功动效
- 集中选择、管理与批量删除历史记录

## 隐私与个性化

- 默认将记录保存在设备本地
- 开启低调显示后，在软件各处隐藏敏感记录名称
- 低调显示覆盖记录、趋势、历史、指数详情、AI 上下文与成功反馈
- 可以分别开启或关闭成功音效与触感反馈
- 支持手动备份与恢复记录，可自行选择 iCloud Drive 等保存位置

## 本地编译助手

仓库内置原生 macOS 可视化编译助手，可选择 IPA 或源代码文件夹、选择“仅 iPhone”，支持菜单栏静默运行，并在设备可连接时定时自动签名安装；同时保留命令行模式。可直接前往 [Release 页面](https://github.com/SkyImplied/dopamine-tracker/releases/latest) 下载，详见 [iPhone编译助手](docs/FlyMe编译助手.md)。

## 视觉设计

- 使用原生 SwiftUI 为 iOS 26 构建
- 采用 Liquid Glass、朦胧极光色彩与克制的空间层次
- 包含自然的页面转场、滚动动效与图表切换动画
- App 图标自动适配浅色与深色模式
- 专注于 iPhone 竖屏使用体验
