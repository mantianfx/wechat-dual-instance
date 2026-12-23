# 微信双开（macOS）

在 Mac 上创建并维护一个独立的 `WeChat2.app`。它复用官方微信的程序文件，但使用独立的 Bundle ID、App Store 收据清理流程和本地签名，因此可以登录第二个微信账号，并在官方微信升级后安全同步版本。

> 本仓库只包含脚本和说明，不包含微信程序、账号、聊天记录或登录数据。

## 功能

- 官方微信版本高于 WeChat2 时，把 WeChat2 同步到官方版本。
- WeChat2 与官方微信版本相同时，直接启动 WeChat2。
- WeChat2 版本高于官方微信时，保持现状并直接启动，绝不降级。
- 同步时保持固定 Bundle ID：`com.tencent.xinWeChat2`。
- 移除复制过来的 `_MASReceipt`、旧签名和 App Store 元数据，然后进行本地 ad hoc 签名。
- 在替换现有 App 前完成严格签名与身份验证。
- 只操作 `/Applications/WeChat.app` 和 `/Applications/WeChat2.app` 的程序本体，不删除或合并微信数据目录。

## 环境要求

- macOS。
- `/Applications/WeChat.app` 已安装，并能从 App Store 正常升级。
- 当前用户能够写入 `/Applications`。大多数 Mac 管理员账户满足这一条件。
- 不需要使用 `sudo`，脚本也不会询问管理员密码。

## 安装

```bash
git clone https://github.com/mantianfx/wechat-dual-instance.git
cd wechat-dual-instance
chmod +x 微信双开.command
cp 微信双开.command "$HOME/Desktop/"
```

然后双击桌面上的 `微信双开.command`。

也可以直接在当前目录运行：

```bash
./微信双开.command
```

首次运行会创建 `/Applications/WeChat2.app`。之后从“应用程序”或 Dock 打开 WeChat2，登录第二个微信账号。

## 升级官方微信

1. 让 App Store 正常升级官方 `/Applications/WeChat.app`。
2. 双击桌面上的 `微信双开.command`。
3. 脚本检测到官方版本更高后，会在临时目录创建新副本、修改独立身份、签名并验证，然后替换 WeChat2。
4. 启动 WeChat2，确认账号和聊天记录正常。

如果 WeChat2 版本已经等于或高于官方微信，脚本不会覆盖或降级它，只会检查其独立身份并启动。

## 数据与签名

脚本不会访问、删除、移动或合并聊天和登录数据。WeChat2 始终使用自己的 Bundle ID：

```text
com.tencent.xinWeChat2
```

macOS 会按 Bundle ID 将它的数据保存在独立容器中。同步只替换 `/Applications/WeChat2.app` 程序本体。

复制官方 App 后，脚本会：

1. 把 Bundle ID 改为 `com.tencent.xinWeChat2`。
2. 移除 `_MASReceipt`、`_CodeSignature` 和 App Store 元数据。
3. 使用本地 ad hoc 签名重新签名。
4. 使用 `codesign --verify --deep --strict` 验证新副本。
5. 验证通过后才替换正在使用的 WeChat2。

这些步骤用于让 App Store 把 WeChat2 识别为另一个本地应用，而不是官方微信的副本。macOS、App Store 或微信未来若改变校验方式，仍可能需要更新脚本。

## 换电脑

换电脑时克隆仓库并再次运行脚本即可重新创建 WeChat2。聊天记录和登录状态不在 Git 仓库中；如需迁移历史消息，请使用微信自带的聊天记录迁移功能或你自己的备份方案。

## 注意

- 本项目不是腾讯官方项目。
- 脚本使用当前 Mac 上已安装的官方微信，不下载或分发腾讯的程序文件。
- 如果账户不能写入 `/Applications`，脚本会停止并保留现有 WeChat2，不会请求或保存管理员密码。
