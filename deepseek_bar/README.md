Language: **English**, [Русский](README_RU.md), [简体中文](README_ZH-HANS.md)

# DeepSeek Panel Plugin for Noctalia

Track DeepSeek API credits and balance, as well as peak/off-peak periods in [Noctalia shell](https://noctalia.dev).

![Plugin Thumbnail](thumbnail.webp)

## Plugin

Plugin ID: `trixden/deepseek_bar`

## Usage

### Widget
- Add the widget to the panel to monitor balance and peaks.

### Panel
- Open/close the panel using the IPC command:
  `noctalia msg panel-toggle trixden/deepseek_bar:panel`

## Features

- **Panel widget**: Displays the DeepSeek balance directly on the Noctalia panel. Display can be disabled.
- **Low balance warning**: If the balance is below the configured threshold, it is displayed in red.
- **Peak period warning**: Track the peak period (cost x2). The panel icon turns yellow one hour before the start, and red during the peak period.
- **Detailed panel**: Displays balance information and a timeline of peak periods.
- **API key storage in system keyring**: Configure key storage in the encrypted system keyring. [Learn more](#system-keyring-setup)

## Settings

Configure the plugin in the Noctalia plugin settings.

- **Key storage type**: Choose where to store the key. It can be stored in the Noctalia configuration file (unencrypted) or in the system keychain (encrypted).
  - **DeepSeek API Key**: If you want to store the key in the Noctalia file, simply add the key created on the [DeepSeek Platform](https://platform.deepseek.com/api_keys) and paste it.
  - **Keyring service name**, **Keyring provider name**: If you want to store the key in the system keychain, save it there and add the service name / provider name to the plugin settings. [Learn more](#system-keyring-setup)
- **Refresh interval**: Specify the balance refresh interval (minutes).
- **Low balance warning threshold**: Specify the amount for the low balance warning threshold.
- **Main currency**: Choose which currency is displayed prominently in the widget and panel. Other currency types will be displayed in the panel.

## System keyring setup

For the system secret storage to work, you must have `gnome-keyring` (for GNOME) or `kwallet` (for KDE) installed and running, as well as the "Secret Tool" utility (`libsecret-tools` on Debian / Ubuntu or `libsecret` on Fedora / Arch).

To store the key in the keyring, run the following command:

```bash
secret-tool store --label="Deepseek API Key" service deepseek-bar provider deepseek
```

- `--label="Deepseek API Key"`: an arbitrary key name
- `service deepseek-bar`: the service name, can be set arbitrarily and changed in the plugin settings
- `provider deepseek`: the provider name, can be set arbitrarily and changed in the plugin settings

Then switch the key storage type to "System keyring" and enter the specified service and provider names.
