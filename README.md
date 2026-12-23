<div align="center">

<b>English</b> · <a href="docs/README.pl.md">Polski</a> · <a href="docs/README.ru.md">Русский</a> · <a href="docs/README.zh.md">中文</a>

<img src="docs/img/banner.png" alt="Cambio">

### All your Claude Code accounts, usage limits and chats in one place. For Windows.

![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-0A84FF?style=flat-square) ![PowerShell](https://img.shields.io/badge/PowerShell-5.1-5391FE?style=flat-square) ![Node.js](https://img.shields.io/badge/Node.js-22%2B-3BA55D?style=flat-square) [![MIT](https://img.shields.io/badge/MIT-D97757?style=flat-square)](LICENSE)

**Cambio connects several Claude accounts and gives them one shared list of chats.**
When one account runs out of its limit, switch to another and keep working in the same chat. Nothing to copy, no signing out and in again.

You always see how much of the 5-hour and weekly limit each account has left. Cambio warns you before a limit ends and can switch for you, once Claude has finished writing. It also tells you when Claude is done, so you don't have to watch the window.

<a href="#install">Install</a> · <a href="#accounts">Accounts</a> · <a href="#limits">Limits and notifications</a> · <a href="#island">Dynamic island</a> · <a href="#summary">Summary</a> · <a href="#chats">Chats</a> · <a href="#themes">Your language, your colors</a> · <a href="#privacy">Privacy</a> · <a href="#phone">Phone panel</a> · <a href="#faq">FAQ</a> · <a href="#contribute">Contribute</a> · <a href="LICENSE">MIT</a>

<table><tr>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="docs/img/accounts-light.png"><img src="docs/img/accounts-dark.png" alt="Accounts"></picture><br><b>Accounts</b><br><sub>See every account with its 5-hour and weekly limit. Switch with one click, and your chats come with you.<br><a href="docs/img/accounts-dark.png">Full size</a></sub><a id="accounts"></a></td>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="docs/img/summary-light.png"><img src="docs/img/summary-dark.png" alt="Summary"></picture><br><b>Summary</b><br><sub>Tokens and cost at API prices, by day, model and chat. Export it to PDF.<br><a href="docs/img/summary-dark.png">Full size</a></sub><a id="summary"></a></td>
</tr></table>

<img src="docs/img/tabs.gif" alt="Every tab opens instantly">
<br><sub><b>Every tab opens instantly</b></sub>

</div>

<a id="features"></a>

## Features

<a id="limits"></a>

### Limits and notifications

<table><tr>
<td width="50%" align="center" valign="top"><img src="docs/img/tray.png" alt="Limits at a glance"><br><b>Limits at a glance</b><br><sub>Point at the Cambio icon next to the clock. You see every account, both limits and today’s cost. Click an account to switch.</sub></td>
<td width="50%" align="center" valign="top"><img src="docs/img/finished.png" alt="Claude has finished"><br><b>Claude has finished</b><br><sub>Working in another window? Cambio tells you when Claude finishes a longer answer or waits for your reply. One click opens the chat.</sub></td>
</tr></table>

You also get a notification when a limit runs low and when it resets. You choose what happens at the limit: nothing, a notification, or an automatic switch with 20 seconds to cancel.

<a id="island"></a>

### Dynamic island

A small black island at the top of the screen. Hover over it to see limits, chats, notes, clipboard, system load, batteries and quick controls.

<div align="center"><img src="docs/img/island.gif" alt="Dynamic island"></div>

<a id="chats"></a><a id="rank"></a>

<table><tr>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="docs/img/chats-light.png"><img src="docs/img/chats-dark.png" alt="Chats"></picture><br><b>Chats</b><br><sub>Search, pin, rename, sort into folders, set reminders, compare and export.<br><a href="docs/img/chats-dark.png">Full size</a></sub></td>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="docs/img/ranking-light.png"><img src="docs/img/ranking-dark.png" alt="Ranking"></picture><br><b>Ranking</b><br><sub>Your biggest chats, models and days, side by side.<br><a href="docs/img/ranking-dark.png">Full size</a></sub></td>
</tr></table>

<a id="themes"></a>

### Your language, your colors

English, Polish, Russian and Chinese. Dark and light theme, six accent colors.

<div align="center"><img src="docs/img/themes.gif" alt="Your language, your colors"></div>

### More

- Codex, OpenCode and Antigravity next to Claude
- Search everything with Ctrl+Alt+F
- Backup and restore
- Optional lock with a PIN or Windows Hello

<a id="install"></a>

## Install

You need Windows 10 or 11, [Claude Desktop](https://claude.ai/download) and [Node.js 22 or newer](https://nodejs.org).

1. Download **[Cambio-Setup.exe](https://github.com/awuu/cambio/releases/latest)** and run it.
2. Click **Install**, then **Open Cambio**.

<p align="center"><img src="docs/img/setup.png" width="380" alt="The window of the Cambio installer"></p>

Already have Cambio? The same file updates it and keeps your accounts, notes and settings. To remove it, use Windows **Settings → Apps**. Your Claude accounts and chats stay.

GitHub builds this file from the code in this repository ([build script](.github/build.ps1), [workflow](.github/workflows/release.yml)). It has no paid publisher certificate, so Windows may show an “unknown publisher” warning. `SHA256SUMS.txt` next to it holds the checksum.

Prefer the source? Click **Code → Download ZIP** above, extract it and double-click **Install.cmd**.

<a id="privacy"></a>

## Privacy

- Cambio has no account, no ads and no tracking. You sign in only in the Claude window, so Cambio never sees your password.
- To show your limits, it reads the sign-in that Claude Desktop keeps on your computer. It uses it in memory only and sends it only to `api.anthropic.com`.
- Accounts, notes and settings stay in the `data` folder on your computer. The phone panel is off until you turn it on.

<a id="phone"></a>

## Phone panel

Open the same view on your phone: over home Wi-Fi with a QR code, or from your own server with Docker. See [app/docker/README.md](app/docker/README.md) (in Polish).

<a id="faq"></a>

## FAQ

<details>
<summary><b>Is this an official Anthropic app?</b></summary>

No. Cambio is an independent project. It is not made, endorsed or supported by Anthropic. Claude is a trademark of Anthropic.

</details>

<details>
<summary><b>Is it allowed?</b></summary>

Use it only with your own accounts and read [Anthropic’s terms](https://www.anthropic.com/legal/consumer-terms) first. They limit how third-party tools may use a Claude sign-in, and switching accounts to get around limits may break them. You use Cambio at your own risk.

</details>

<details>
<summary><b>Why did the limits stop showing?</b></summary>

Cambio uses an unofficial address to read them. Anthropic can change it at any time.

</details>

<details>
<summary><b>Does it work on Mac or Linux?</b></summary>

Not yet.

</details>

<a id="contribute"></a>

## Contribute

Click **Fork** to get your own copy, change it and open a pull request.

License: [MIT](LICENSE). You may use, change and share it.
