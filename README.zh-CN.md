# Subscribe

[English setup guide](README.md) · **简体中文**

Subscribe 是一款 macOS 菜单栏应用，可以分别管理两份代理订阅。你可以查看剩余流量、复制客户端专用链接，或显示二维码给手机扫码。连接节点、执行分流规则和更新节点列表仍由代理客户端负责。

请准备自己的订阅地址。只有一条链接也可以使用。

**[下载 Subscribe 的 macOS 安装包](https://github.com/Passer-montanus/Subscribe/releases/latest/download/Subscribe-macOS-universal.dmg)** · [ZIP 压缩包](https://github.com/Passer-montanus/Subscribe/releases/latest/download/Subscribe-macOS-universal.zip) · [版本说明与校验值](https://github.com/Passer-montanus/Subscribe/releases/latest)

## 在 macOS 14 或更高版本上安装

1. 下载通用版 DMG。同一个安装包适用于 Apple 芯片和 Intel Mac，无需安装开发工具。
2. 打开 DMG，把 **Subscribe** 拖到 **Applications（应用程序）**，然后推出磁盘映像。如果下载的是 ZIP，解压后将 **Subscribe.app** 移到「应用程序」。
3. 从「应用程序」启动 Subscribe，点 **添加订阅**。

**首次打开**　此版本采用本地临时签名，未经 Apple 公证，macOS 可能会阻止打开。请核对发布页的文件校验值，参考 [Apple 安全打开应用的说明](https://support.apple.com/zh-cn/102445) 再决定是否打开。也可以在本机从源码构建。

![两份模拟订阅的流量和客户端选择界面](docs/dashboard-zh.png)

*界面示例使用虚构订阅和模拟流量数据。*

**AI 生成内容说明（AIGC）**　开发过程中使用了 OpenAI Codex 生成代码、测试、图标绘制脚本和文档。图标和界面示例由 Swift 在本机渲染。Subscribe 运行时不调用 AI 服务。

## 从源码构建（可选）

需要 **macOS 14 或更高版本**，并安装包含 Swift 的 Xcode 工具链。在「终端」中运行以下命令。

```sh
git clone https://github.com/Passer-montanus/Subscribe.git
cd Subscribe
./build.command
open .build/Subscribe.app
```

构建脚本会按当前架构编译，在本机进行临时签名并验证应用。你可以把 `.build/Subscribe.app` 拷贝到「应用程序」文件夹。系统首选语言为中文时，界面使用简体中文，其他语言默认显示英文。

运行 `./Tools/package.command` 可在 `.build/release/` 生成通用版 DMG、ZIP 和 SHA-256 校验值。

## 添加第一份订阅

1. 从服务商后台复制 HTTPS 订阅链接。请使用平时粘贴到代理客户端的地址，避免误填后台登录页。
2. 选中 **订阅一 → 添加订阅**，填写 **名称**，把链接粘贴到 **原始链接**。
3. 第一次使用时，保留默认的 **GET** 和 **Subscribe/1.0** 即可。只有一条链接时，其他客户端专用地址全部留空。
4. 点 **保存**。Subscribe 会把配置保存到本机 macOS 钥匙串，并立即查询用量。若 macOS 弹出钥匙串授权提示，请先核对应用名称再授权。
5. 选择 **原始订阅**。如要导入手机，在 Mac 上点 **显示二维码**，再用手机代理客户端扫码。如要导入电脑，点 **复制链接**，粘贴到客户端的订阅设置。最后在客户端里保存并更新订阅。

如有另一家服务商或另一份套餐，选中 **订阅二**，重复上述操作。两张卡片分别保存设置和显示用量。

<img src="docs/settings-zh.png" width="565" alt="添加订阅时填写原始链接和可选的客户端专用链接">

## 配置客户端专用链接和用量查询

选中卡片，点 **编辑**。表格中的网址仅用于演示字段格式，实际使用时请替换成服务商提供的完整链接。

| 字段 | 示例 | 填写说明 |
| --- | --- | --- |
| 名称 | `旅行` | 输入 1 至 24 个字符的名称。 |
| 原始链接 | `https://example.com/subscription` | 用于查询用量，也是选择 **原始订阅** 时复制或扫码的地址。 |
| 用量请求 | `GET` | 服务商确认 HEAD 响应也带有流量信息时，才选择 `HEAD`。 |
| User-Agent | `Subscribe/1.0` | 有特殊要求时填写服务商推荐的值，最多 128 个可打印的 ASCII 字符。 |
| Clash / Mihomo | `https://example.com/clash` | 如果服务商提供专用订阅，请在此粘贴完整链接。 |

在 **客户端链接（选填）** 中，**Shadowrocket（小火箭）**、**v2rayNG**、**v2rayN** 和 **其他客户端** 的填写方式相同。客户端列表只显示已保存的链接。Subscribe 直接使用填写的地址，不转换格式，也不追加参数。如果服务商能自动识别客户端，各设备都可以使用 **原始订阅**。

请求方法和 User-Agent 只影响 Subscribe 对原始链接的用量查询。各客户端独立拉取订阅，导入之后即使 Mac 关机也能自行更新。

## 查看用量和管理订阅

- 圆环表示剩余流量的百分比。已用流量等于上传量加下载量，单位为 GiB。服务商提供到期日期时，卡片会显示该日期。
- 启动应用和保存配置时会立即查询。可选择 **每分钟更新**（默认）、**每 5 分钟更新**、**每 15 分钟更新** 或 **手动更新**。按 **⌘R** 可立即刷新两张卡片。服务商的统计数据可能更新得更慢。
- 关闭窗口后，Subscribe 仍在菜单栏运行。按 **⌘Q** 完全退出。
- 要从这台 Mac 删除配置，选择 **编辑 → 移除** 并确认。服务商账号和已经导入客户端的配置都会保留。

## 常见问题

| 现象 | 处理方法 |
| --- | --- |
| 保存时提示地址无效 | 检查所有已填写的地址。每条链接都要使用 HTTPS，长度不超过 512 个 UTF-8 字节。避免空格、内嵌的用户名或密码，以及 `#` 片段。 |
| 可以导入但看不到用量 | 尝试 `GET` 和服务商推荐的 User-Agent。向服务商确认原始链接是否返回 HTTP 200 和 `Subscription-Userinfo` 响应头。缺少用量信息时仍可复制链接或扫码。 |
| 请求跳转或失败 | 请向服务商索取跳转后的最终 HTTPS 地址。Subscribe 会拒绝重定向。若返回 HTTP 429，请延长刷新间隔或改为手动更新。 |
| 客户端扫码后无法导入 | 核对选中的链接，尝试 **复制链接** 并粘贴到客户端的订阅设置。必要时向服务商索取该客户端的专用格式。 |
| 无法访问钥匙串 | 解锁登录钥匙串后点 **重试**。重新构建应用后，系统可能再次请求授权。 |

## 隐私与开发

订阅配置保存在本机钥匙串中。应用偏好设置记录选中的卡片、客户端和刷新间隔。流量数据只保留在本次运行的内存中。Subscribe 使用临时网络会话向原始链接查询用量，读取响应头后取消正文传输。

二维码包含完整订阅地址。请勿把二维码或链接放进截图、问题报告或代码提交。二维码由本机生成，两分钟后自动隐藏。应用仍在运行时，如果剪贴板内容没有被替换，Subscribe 会在复制两分钟后清除该链接。剪贴板管理工具可能另存副本。如果订阅链接泄露，请在服务商后台重置。

运行 `./test.command` 执行离线检查。需要二次开发时，可从 [配置校验与钥匙串存储](Sources/Profile.swift)、[用量请求与解析](Sources/Traffic.swift)、[定时刷新](Sources/Model.swift) 和 [二维码与剪贴板处理](Sources/Sharing.swift) 入手。

服务商可以参考以下模拟响应头提供用量信息。

```http
Subscription-Userinfo: upload=1048576; download=2097152; total=1073741824; expire=0
```

上传量、下载量和总量三个字段均为必填，单位为字节，且 `total` 必须大于零。可选的 `expire` 使用以秒为单位的 Unix 时间戳。该字段为零或缺失时，界面会显示未标注到期日。
