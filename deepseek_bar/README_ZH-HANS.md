语言: [English](README.md), [Русский](README_RU.md), **简体中文**

# Noctalia 的 DeepSeek 面板插件

在 [Noctalia shell](https://noctalia.dev) 中跟踪 DeepSeek API 的额度和余额，以及高峰/非高峰时段。

![Plugin Thumbnail](thumbnail_zh-hans.webp)

## 插件

插件 ID：`trixden/deepseek_bar`

## 使用方法

### 小组件
- 将小组件添加到面板，以监控余额和高峰时段。

### 面板
- 使用 IPC 命令打开/关闭面板：
  `noctalia msg panel-toggle trixden/deepseek_bar:panel`

## 功能

- **面板小组件**：直接在 Noctalia 面板上显示 DeepSeek 余额。可以禁用显示。
- **低余额警告**：如果余额低于设定阈值，将以红色显示。
- **高峰时段警告**：跟踪高峰时段（费用 x2）。面板图标会在开始前一小时变为黄色，在高峰时段变为红色。
- **详细面板**：显示余额信息和高峰时段的时间线。
- **将 API 密钥存储在系统密钥环中**：配置将密钥存储在加密的系统密钥环中。[了解更多](#系统密钥环设置)

## 设置

在 Noctalia 插件设置中配置插件。

- **密钥存储类型**：选择密钥的存储位置。它可以存储在 Noctalia 配置文件中（未加密），或存储在系统密钥环中（加密）。
  - **DeepSeek API 密钥**：如果要将密钥存储在 Noctalia 文件中，只需添加在 [DeepSeek Platform](https://platform.deepseek.com/api_keys) 创建的密钥并粘贴即可。
  - **密钥环服务名称**、**密钥环提供商名称**：如果要将密钥存储在系统密钥环中，请先将其保存到其中，然后将服务名称 / 提供商名称添加到插件设置中。[了解更多](#系统密钥环设置)
- **刷新间隔**：指定余额刷新间隔（分钟）。
- **低余额警告阈值**：指定低余额警告阈值的金额。
- **主要货币**：选择在小组件和面板中突出显示哪种货币。其他货币类型将显示在面板中。

## 系统密钥环设置

为使系统秘密存储正常工作，必须安装并运行 `gnome-keyring`（适用于 GNOME）或 `kwallet`（适用于 KDE），以及 "Secret Tool" 工具（Debian / Ubuntu 上的 `libsecret-tools`，或 Fedora / Arch 上的 `libsecret`）。

要将密钥存储到密钥环中，请运行以下命令：

```bash
secret-tool store --label="Deepseek API Key" service deepseek-bar provider deepseek
```

- `--label="Deepseek API Key"`：任意密钥名称
- `service deepseek-bar`：服务名称，可任意设置并在插件设置中更改
- `provider deepseek`：提供商名称，可任意设置并在插件设置中更改

然后将密钥存储类型切换为“系统密钥环”，并输入指定的服务名称和提供商名称。
