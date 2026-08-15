# iPhone编译助手

iPhone编译助手提供原生 macOS 可视化界面，用于刷新开发签名、构建或重签 App，并通过 Wi-Fi 安装到已经配对的 iPhone。仓库同时保留命令行版本。

## 可视化 App（推荐）

构建并启动：

```bash
./script/build_and_run.sh
```

生成的 App 位于：

```text
dist/iPhone编译助手.app
```

之后可以直接双击运行。界面支持：

- 点击选择或直接拖入 `.ipa`；
- 选择包含 `.xcworkspace` 或 `.xcodeproj` 的源代码文件夹；
- 自动识别工程及可用 Scheme；
- 选择“仅 iPhone”或“iPhone + Watch”；
- 选择当前在线且已配对的 iPhone；
- 查看开发证书、Xcode 状态及实时日志；
- 一键签名、构建并通过 Wi-Fi 安装。
- 开启静默后台模式，隐藏 Dock 与应用切换器图标，并从菜单栏恢复窗口；
- 保存上次输入、设备、Scheme、安装组合和签名团队；
- iPhone 可连接时，按 1～168 小时的自定义周期自动签名并安装。

选择“仅 iPhone”时，助手会从产物中移除 `Watch` 目录，再重新签署主 App。选择“iPhone + Watch”时，Watch App 会保留在 iPhone App 内，由 iPhone 负责同步安装到配对的 Apple Watch。

使用 IPA 时，本机必须已经存在适用于 IPA 内各 Bundle ID 和目标 iPhone 的开发描述文件。若缺少描述文件，先选择对应源码构建一次，让 Xcode 自动创建。

重签后的 IPA 会保存在 `~/Downloads`。

## 静默后台与自动刷新

在主界面“自动刷新”卡片中开启自动签名安装，并设定执行间隔。助手到期后会先检查 iPhone：设备未连接时继续等待，每分钟重试连接；成功安装后才开始计算下一个周期。自动任务只会在 App 正在运行且 Mac 已登录时执行。

“静默后台运行”开启后，主窗口、Dock 和应用切换器图标会隐藏，但菜单栏保留手机图标。可从菜单栏查看状态、立即安装、打开设置或恢复主窗口。

## Apple ID 与签名身份

助手不内置任何固定 Apple ID，也不会读取或保存账号密码。它只使用当前 Mac 上 Xcode 已登录账号产生的 Apple Development 证书和描述文件。把 App 发给别人后，对方可以在自己的 `Xcode > Settings > Accounts` 登录自己的 Apple ID，并在助手中选择自己的签名身份。

源码模式会沿用 Xcode 工程中配置的开发团队，并请求 Xcode 自动更新描述文件；因此换一台 Mac 使用时，应先在 Xcode 中将工程的 Signing Team 切换为该用户自己的团队。IPA 模式无法仅凭 IPA 创建全部 App ID，因此对方本机仍需已有匹配 IPA 内 Bundle ID、所选 iPhone 和签名团队的有效描述文件。

## Apple 的限制

- 免费 Apple ID 的开发签名通常只有约 7 天有效期。助手可以自动刷新，但不能把 7 天改成永久。
- 加入付费 Apple Developer Program 后，直接开发安装的签名通常可以使用更久；也可以使用 TestFlight，但每个测试构建仍有 90 天期限。
- iPhone 需要开启“开发者模式”，至少通过数据线与这台 Mac 配对过一次，并允许网络连接。之后可在同一网络下安装。
- 自动刷新时，Mac 必须已登录，Xcode 中的 Apple ID/钥匙串证书可用，iPhone 也需要处于可连接状态。

## 命令行版本

### 第一次检查

在仓库根目录运行：

```bash
tools/flyme-assistant doctor
```

它会检查 Xcode、开发证书、FlyMe 与 Watch App 描述文件，以及已配对的 iPhone。

### 从源码构建并安装

```bash
tools/flyme-assistant install-source
```

此命令会：

1. 自动发现已配对的 iPhone；
2. 调用 Xcode 自动签名服务刷新免费描述文件；
3. 构建 iPhone App 和 Watch App；
4. 使用 `devicectl` 通过 Wi-Fi 安装到 iPhone。

如有多台 iPhone，可明确指定名称或 UDID：

```bash
tools/flyme-assistant install-source --device "Sky’s iPhone 16 Pro"
```

### 重签已有 IPA 并安装

```bash
tools/flyme-assistant install-ipa release/FlyMe-AltStore-unsigned.ipa
```

助手会先让 Xcode 刷新 FlyMe 主 App 与 Watch App 的描述文件，再按嵌套顺序重签 IPA，最后安装到 iPhone。签好的 IPA 保存在：

```text
.build/FlyMeAssistant/Signed/
```

当前重签入口故意只接受 Bundle ID 为 `com.skyimplied.FlyMe` 的 FlyMe IPA，不会签第三方 App。

### 每 3 天自动尝试刷新

```bash
tools/flyme-assistant schedule
```

这会安装一个当前用户的 macOS LaunchAgent。它在登录后运行，并每 3 天尝试一次源码构建与安装。若当时 iPhone 不在线，本次会失败，之后仍会按计划重试。

查看日志：

```bash
tail -f ~/Library/Logs/FlyMeAssistant.log
```

移除定时任务：

```bash
tools/flyme-assistant unschedule
```

## 常见问题

如果提示没有设备，请先确认：

- iPhone 与 Mac 在同一 Wi-Fi 或局域网；
- iPhone 已解锁；
- “设置 > 隐私与安全性 > 开发者模式”已开启；
- Xcode 的 Devices and Simulators 中已勾选通过网络连接。

如果提示没有证书或无法更新描述文件，请打开一次 Xcode 的 Settings > Accounts，确认 Apple ID 仍处于登录状态，然后重新运行助手。
