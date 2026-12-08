# FlyMe Google 登录与云同步

## 配置 Firebase

1. 在 [Firebase 控制台](https://console.firebase.google.com/) 创建一个 FlyMe 项目。在项目中添加 iOS 应用，Bundle ID 填 `com.skyimplied.FlyMe`。如果构建时改过 Bundle ID，填写实际使用的值。
2. 打开 **Authentication → Sign-in method**，启用 **Google** 并选择项目支持邮箱。重新下载最新的 `GoogleService-Info.plist`。
3. 创建 **Cloud Firestore Standard** 的默认数据库并选择区域。在 **Firestore Database → Rules** 发布本仓库的 [firestore.rules](../firestore.rules)。规则限制每个账号只能读取和写入自己的打卡记录。若使用的 Firebase 项目已有其他应用，先将这些路径的规则合并到现有规则中。
4. 在仓库目录运行下列命令，然后重新构建 iPhone 应用。

   ```sh
   python3 script/configure_firebase.py ~/Downloads/GoogleService-Info.plist
   ```

   脚本会生成受 Git 忽略的本地 Xcode 配置。Xcode 构建时会填入 Firebase 的客户端配置和 Google OAuth 回调地址。可用同一份 Firebase 配置构建供多个用户使用的安装包。

## 在 iPhone 上验证

- 打开 **设置 → 账号与云同步**，点「登录账号」，在面板内使用 Google 登录，然后新建一条测试记录。等待状态显示「已与云端同步」。
- 设置页会显示待同步变更数量和上次完成同步的时间。也可以点「立即同步」主动连接云端并同步待处理变更。
- 在另一台 iPhone 登录同一个账号，确认记录出现。删除记录并确认第一台设备也更新。
- 断网时新增一条记录，重启 App 后再联网，确认该记录上传成功。
- 如果要同步此前未登录时的记录，在「记录管理」点「导入未登录时的记录」，确认目标账号和记录数后选择「导入并同步」。退出后可以继续查看未登录时的记录。再次登录同一账号后可以查看该账号的本机数据，并继续上传待同步的变更。

同步范围包含打卡分类、日期、备注和子类型。Apple Watch 通过 iPhone 同步；首次启用或切换账号后，打开手表端获取 iPhone 的最新状态。在「设置 → 手动备份与导入」可导出当前显示的记录，也可以通过系统文件选择器导入已有的 JSON 备份。

## 好友排行榜

- 发布当前版本的 [Firestore 规则](../firestore.rules) 后，底部「好友」就可以使用现有 Google 登录。首次进入时保存好友资料，默认使用 Google 昵称和头像。选择照片后，App 会上传压缩后的头像。
- 对方开启「允许通过 Google 邮箱找到我」后，可在「添加好友」输入完整邮箱并发送申请。对方接受后，双方成为好友。
- 「参与好友排行榜」需要用户开启。已确认的好友可以看见榜上昵称、头像、最近同步的自律指数和最近一次打卡时间。所有打卡类型都参与最近时间计算。排行榜可下拉刷新。
- 「好友 → 起飞指数榜」按北京时间的自然月统计起飞次数，次数相同并列，同时显示上一次起飞时间。在榜单页开启「参与起飞榜」后，已确认的好友可查看这两项数据。关闭分享会移除自己的榜单成绩。使用此榜前需发布新版 Firestore 规则。
