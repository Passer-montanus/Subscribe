# Subscribe

<!-- profile: Tools / Desktop Apps | Subscribe | Track proxy data usage on macOS -->

**English** · [简体中文配置指南](README.zh-CN.md)

Subscribe is a macOS menu bar app for two independent proxy subscriptions. Check remaining data, copy a client link or show a QR code for your phone. Your proxy client handles connections, routing rules and updates to its node list.

You supply the subscription URLs. A single link is enough to get started.

**[Download Subscribe for macOS](https://github.com/Passer-montanus/Subscribe/releases/latest/download/Subscribe-macOS-universal.dmg)** · [ZIP](https://github.com/Passer-montanus/Subscribe/releases/latest/download/Subscribe-macOS-universal.zip) · [Release notes and checksums](https://github.com/Passer-montanus/Subscribe/releases/latest)

## Install on macOS 14 or later

1. Download the universal DMG for Apple silicon and Intel Macs. No developer tools are required.
2. Open the disk image, drag **Subscribe** to **Applications**, then eject the image. If using the ZIP, extract it and move **Subscribe.app** to **Applications**.
3. Launch Subscribe from Applications and select **Add subscription**.

**First launch** — This build has an ad hoc signature and has not been notarized by Apple. macOS may block it. Verify the download against the release checksums and review [Apple’s guidance](https://support.apple.com/en-us/102445) before opening it. You can also build locally from source.

![Subscribe dashboard showing two sample plans](docs/dashboard-en.png)

*The interface previews use fictional subscriptions and sample data.*

**AI disclosure** — OpenAI Codex generated code, tests, the icon drawing script and documentation for this project. Swift renders the icon and interface previews locally. Subscribe uses no AI service at runtime.

## Optional build from source

Use a Mac running **macOS 14 or later** with an Xcode toolchain that includes Swift. Run these commands in Terminal.

```sh
git clone https://github.com/Passer-montanus/Subscribe.git
cd Subscribe
./build.command
open .build/Subscribe.app
```

The script builds for the current architecture, applies an ad hoc signature and verifies the app. You can copy `.build/Subscribe.app` to your Applications folder. The interface follows your preferred language, with Simplified Chinese for Chinese and English otherwise.

Run `./Tools/package.command` to generate a universal DMG, ZIP and SHA-256 checksums in `.build/release/`.

## Add your first subscription

1. Copy the HTTPS subscription URL from your provider. Use the same link you would paste into a proxy client.
2. Select **Subscription 1 → Add subscription**. Enter a **Name** and paste the link into **Original URL**.
3. Leave **GET** and **Subscribe/1.0** as they are for the first attempt. Leave the optional client URLs blank if you only have one link.
4. Click **Save**. Subscribe stores the profile in the local macOS Keychain and immediately checks usage. If macOS requests Keychain access, verify the app name before granting it.
5. Select **Original link**. Choose **Show QR** and scan from your phone's proxy client, or choose **Copy link** and paste into the client's subscription settings. Save and refresh the subscription in that client.

Repeat with **Subscription 2** for another provider or plan. Each card has its own settings and quota.

<img src="docs/settings-en.png" width="565" alt="Add subscription form with the original URL and optional client links">

## Configure client links and usage checks

Select a card and click **Edit**. These URLs are fictional examples for illustrating the fields. Replace them with complete links from your provider.

| Field | Example | What to enter |
| --- | --- | --- |
| Name | `Travel` | A label of 1–24 characters. |
| Original URL | `https://example.com/subscription` | The main URL for usage checks and the **Original link** option. |
| Usage request | `GET` | Choose `HEAD` only if the provider includes usage headers in HEAD responses. |
| User-Agent | `Subscribe/1.0` | Use the provider's recommended value if required. The limit is 128 printable ASCII characters. |
| Clash / Mihomo | `https://example.com/clash` | A complete client-specific subscription URL, if supplied. |

Under **Client links (optional)**, **Shadowrocket**, **v2rayNG**, **v2rayN** and **Other client** work the same way. Only saved links appear in the client list. Subscribe copies or encodes each URL as supplied. It does not generate client formats or add parameters. If the provider detects the client automatically, use **Original link** on each device.

The method and User-Agent only apply to usage checks against the original URL. Each client fetches its own subscription independently, even when your Mac is off.

## Read the dashboard

- The ring shows the percentage remaining. Used data is upload plus download, displayed in GiB. Expiry is shown when supplied.
- Subscribe checks on launch and after saving a profile. Choose **Every minute** (default), **Every 5 minutes**, **Every 15 minutes** or **Manual**. Press **⌘R** to check both cards now. Providers may update their counters less frequently.
- Closing the window leaves Subscribe running in the menu bar. Press **⌘Q** to quit.
- To remove a profile from this Mac, choose **Edit → Remove** and confirm. This leaves the provider account and previously imported client configurations intact.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| A URL is rejected | Check all filled fields. Each URL must use HTTPS and fit within 512 UTF-8 bytes. Avoid spaces, embedded usernames or passwords, and `#` fragments. |
| Usage is missing | Try `GET` and the provider's recommended User-Agent. Ask whether the original URL returns `Subscription-Userinfo` with HTTP 200. You can still copy or scan a saved link when the header is missing. |
| A request redirects or fails | Use the final HTTPS URL from the provider. Subscribe refuses redirects. For HTTP 429, choose a longer interval or manual refresh. |
| A client cannot import a QR code | Check the selected link and try **Copy link** in the client's subscription settings. Ask the provider for that client's format if needed. |
| Keychain access is denied | Unlock the login keychain and click **Retry**. A rebuilt app may prompt for access again. |

## Privacy and development

Profiles stay in the local Keychain. App preferences store the selected slot, client and refresh interval. Usage readings stay in memory for the current session. Quota requests go to your configured original URL using an ephemeral session. Subscribe reads the response headers and cancels the body transfer.

A QR code contains the full subscription URL. Keep it out of screenshots, bug reports and commits. Subscribe generates codes locally and hides them after two minutes. While running, it clears a link it copied after two minutes if nothing else has replaced it. Clipboard managers may keep their own copies. If a link leaks, rotate it with the provider.

Run `./test.command` for offline checks. To adapt the app, start with [profile validation and Keychain storage](Sources/Profile.swift), [usage requests and parsing](Sources/Traffic.swift), [refresh scheduling](Sources/Model.swift) and [QR and clipboard handling](Sources/Sharing.swift).

A compatible provider response includes a header like this synthetic example.

```http
Subscription-Userinfo: upload=1048576; download=2097152; total=1073741824; expire=0
```

The three byte counts are required and `total` must be positive. The optional `expire` value is a Unix timestamp in seconds. A zero or missing value leaves the expiry unspecified.
