<div align="center">

<b>English</b> · <a href="docs/README.pl.md">Polski</a> · <a href="docs/README.ru.md">Русский</a> · <a href="docs/README.zh.md">中文</a>

<img src="docs/img/banner.png" alt="Cambio">

### All your Claude Code accounts, usage limits and chats in one place. For Windows.

![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-0A84FF?style=flat-square) ![PowerShell](https://img.shields.io/badge/PowerShell-5.1-5391FE?style=flat-square) ![Node.js](https://img.shields.io/badge/Node.js-22%2B-3BA55D?style=flat-square) [![MIT](https://img.shields.io/badge/MIT-D97757?style=flat-square)](LICENSE)

**Cambio connects several Claude accounts and gives them one shared list of chats.**
When one account runs out of its limit, switch to another and keep working in the same chat. Nothing to copy, no signing out and in again.

You always see how much of the 5-hour and weekly limit each account has left. Cambio warns you before a limit ends and can switch for you, once Claude has finished writing. It also tells you when Claude is done, so you don't have to watch the window.

<a href="#install">Install</a> · <a href="#accounts">Accounts</a> · <a href="#summary">Summary</a> · <a href="#limits">Limits and notifications</a> · <a href="#phone">Phone panel</a> · <a href="#island">Dynamic island</a> · <a href="#find">Find and switch</a> · <a href="#chats">Chats</a> · <a href="#themes">Your language, your colors</a> · <a href="#safe">Backup and reports</a> · <a href="#privacy">Privacy</a> · <a href="#faq">FAQ</a> · <a href="#contribute">Contribute</a> · <a href="LICENSE">MIT</a>

<table><tr>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="docs/img/accounts-light.png"><img src="docs/img/accounts-dark.png" alt="Accounts"></picture><br><b>Accounts</b><br><sub>See every account with its 5-hour and weekly limit. Switch with one click, and your chats come with you.<br><a href="docs/img/accounts-dark.png">Full size</a></sub><a id="accounts"></a></td>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="docs/img/summary-light.png"><img src="docs/img/summary-dark.png" alt="Summary"></picture><br><b>Summary</b><br><sub>Tokens and cost at API prices, by day, model and chat, for one account or all of them. Export it to PDF.<br><a href="docs/img/summary-dark.png">Full size</a></sub><a id="summary"></a></td>
</tr></table>

<img src="docs/img/tabs.gif" alt="Every tab opens instantly">
<br><sub><b>Every tab opens instantly</b></sub>

</div>

<a id="features"></a>

## Features

<a id="limits"></a>

### Limits and notifications

<table><tr>
<td width="50%" align="center" valign="top"><img src="docs/img/limit.png" alt="Before a limit ends"><br><b>Before a limit ends</b><br><sub>At 80, 90 or 95% a red notification shows which account still has room. One click switches to it, and your chats stay.</sub></td>
<td width="50%" align="center" valign="top"><img src="docs/img/finished.png" alt="Claude has finished"><br><b>Claude has finished</b><br><sub>Working in another window? Cambio tells you when Claude finishes a longer answer or waits for your reply. One click opens the chat.</sub></td>
</tr><tr>
<td width="50%" align="center" valign="top"><img src="docs/img/tray.png" alt="Limits at a glance"><br><b>Limits at a glance</b><br><sub>Point at the Cambio icon next to the clock. You see every account, both limits and today’s cost. Click an account to switch.</sub></td>
<td width="50%" align="center" valign="top"><img src="docs/img/notifications.png" alt="You choose what to be told"><br><b>You choose what to be told</b><br><sub>Do nothing at the limit, get a notification, or let Cambio switch for you. Turn each notification on or off.<br><a href="docs/img/notifications.png">Full size</a></sub></td>
</tr></table>

**Automatic switching** waits until Claude stops writing and gives you 20 seconds to cancel. You also get a notification when a used-up limit resets.

**Your order:** set which account comes next when one runs out. Cambio skips an account that has used 80% or more, and if all of them have, it picks the one with the most left.

**Chrome follows the account:** the Claude extension only works on the same account as Claude. Give each account its own Chrome profile once, and Cambio opens the right one when you switch. It never touches your passwords or cookies.

**Interrupted work:** when you switch while Claude is writing, Cambio closes it the normal way, so Claude can pick the work up again on the other account. If a chat does not come back within two minutes, Cambio shows it so you can open it with one click.

**Reserve:** set 10, 20 or 30% of the limit aside for urgent work, and Cambio warns you when you start using it.

**What used my limit?** When the 5-hour limit jumps, Cambio shows which chat caused it.

**Sounds and grouping:** pick a separate sound for “finished” and “waiting”. Several chats at once share one notification.

<a id="phone"></a>

### Phone panel

<div align="center"><img src="docs/img/phone.png" alt="Phone panel"></div>

The same accounts, limits, charts, ranking and chat list on your phone. Add it to the home screen and it opens like an app. Accounts and settings are view only there, so nobody can switch them from it.

- **Working now:** see which chats are working, for how long, what they are doing and how many agents help. A chat that waits for you is marked. The same list is on the Accounts page on your computer.
- **On your home Wi-Fi:** Settings → Panel and phone → This network, then scan the QR code. No server needed.
- **From anywhere:** run it on your own server with Docker. See [app/docker/README.md](app/docker/README.md).
- **Notifications on your phone:** your server sends one when a limit runs low, and when Claude finishes or waits and nobody has been at the computer for a minute. They need the server version with HTTPS.
- **Chats on your phone:** Cambio lists chats with Remote Control turned on, so you can open them in the Claude app.
- **iPhone widgets:** three sizes, each with its own content: the account in use, all accounts, or working chats with accounts and tokens. In the panel choose Settings → Widgets, pick a background, a photo and colors, then paste the ready code into the free [Scriptable](https://scriptable.app) app. iOS refreshes widgets about every dozen minutes.

<div align="center"><img src="docs/img/widgets.png" width="760" alt="iPhone widgets"></div>

<a id="island"></a>

### Dynamic island

A small black island at the top of the screen. Hover over it to open these tabs:

<div align="center"><img src="docs/img/island.gif" alt="Dynamic island"></div>

- **Limits, chats and usage** of the account you use now
- **Notes and clipboard history**, kept on your computer; the clipboard history is encrypted
- **Music** with cover art and controls
- **System load and batteries** of your mouse, keyboard and headphones
- **Quick controls** for Wi-Fi, Bluetooth and brightness

Pin it to the edge, let it float or shrink it to a line. You choose which tabs it shows. It hides during full-screen video.

<a id="find"></a>

### Find and switch from any app

<table><tr>
<td width="50%" align="center" valign="top"><img src="docs/img/search.png" alt="Search everything · Ctrl+Alt+F"><br><b>Search everything · Ctrl+Alt+F</b><br><sub>Accounts, chats, settings, notes and clipboard in one box. It can also search inside your conversations.</sub></td>
<td width="50%" align="center" valign="top"><img src="docs/img/switch.png" alt="Switch account · Ctrl+Alt+K"><br><b>Switch account · Ctrl+Alt+K</b><br><sub>Type a letter or two, press Enter. You see the free limit of each account before you switch.</sub></td>
</tr></table>

<a id="chats"></a><a id="rank"></a>

### Chats

<table><tr>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="docs/img/chats-light.png"><img src="docs/img/chats-dark.png" alt="All chats in one list"></picture><br><b>All chats in one list</b><br><sub>Chats from every account in the same order. Search, pin, rename, archive, add colors and sort them into folders.<br><a href="docs/img/chats-dark.png">Full size</a></sub></td>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="docs/img/ranking-light.png"><img src="docs/img/ranking-dark.png" alt="Ranking"></picture><br><b>Ranking</b><br><sub>Your biggest chats, models and days, side by side.<br><a href="docs/img/ranking-dark.png">Full size</a></sub></td>
</tr><tr>
<td width="50%" align="center" valign="top"><img src="docs/img/timeline.png" alt="Project timeline"><br><b>Project timeline</b><br><sub>What was done in a project and when, collected from all its chats.<br><a href="docs/img/timeline.png">Full size</a></sub></td>
<td width="50%" align="center" valign="top"><img src="docs/img/compare.png" alt="Compare two copies"><br><b>Compare two copies</b><br><sub>See what each copy of a chat has that the other does not, then archive the spare one.<br><a href="docs/img/compare.png">Full size</a></sub></td>
</tr></table>

- **Summarize** a long chat, or **preview** it without opening Claude
- **Reminders:** Cambio brings you back to a chat at the time you pick
- **Export** a chat to a web page or Markdown
- **Automatic folders** by project
- **Notes:** write one sentence on a chat, such as where you left off
- **Project folder:** open it in Windows Explorer from a chat’s menu
- **Saved filters:** a folder, a period and a search in one click
- **Undo:** 10 seconds to take back archiving or renaming

<a id="rtk"></a>

### Save tokens with RTK

[RTK](https://github.com/rtk-ai/rtk) is a separate free program (Apache 2.0) that shortens command output before Claude reads it. The RTK tab shows how many tokens it saved, for any period and for each command. If you do not have it, Cambio downloads it from its authors, verifies the checksum and connects it to Claude Code. One click removes it again. The numbers are RTK’s own estimate and cover command output only.

<div align="center"><img src="docs/img/rtk.png" width="760" alt="RTK tab"></div>

<a id="themes"></a>

### Your language, your colors

English, Polish, Russian and Chinese. Dark and light theme, six accent colors. Give each account a photo, or an emoji and a color.

<div align="center"><img src="docs/img/themes.gif" alt="Your language, your colors"></div>

<div align="center"><img src="docs/img/badge.png" width="640" alt="Emoji and color for an account"><br><sub><b>Emoji and color for an account</b></sub></div>

<a id="safe"></a>

### Backup and reports

<table><tr>
<td align="center" valign="top"><img src="docs/img/backup.png" alt="Backup and reports"><br><b>Backup and reports</b><br><sub>Back up by hand or every week, with or without the conversations, and restore from a file, also on another computer. Get a PDF usage report every Monday.<br><a href="docs/img/backup.png">Full size</a></sub></td>
</tr></table>

### More

- **Other agents:** Codex, OpenCode and Antigravity next to Claude
- **Hide your data:** the eye on the Accounts page covers account names, e-mails and chat titles, on your computer and phone. Handy for screenshots
- **Lock** with a PIN or Windows Hello, off by default
- **Stays awake:** the computer does not go to sleep while Claude works, when plugged in
- **Tutorial** that shows you around at the first start
- **Which account is this?** The account name and color at the top of the Claude window, and a warning when two accounts are open
- **Text size:** three sizes
- **Report a problem:** prepares a description without your accounts, e-mails, chat names or folders. You check it and send it yourself

<a id="install"></a>

## Install

You need Windows 10 or 11. If [Node.js](https://nodejs.org) 22 or newer is missing, the installer adds it for you, only for Cambio. To switch accounts you also need [Claude Desktop](https://claude.ai/download), which you can install later.

1. Download **[Cambio-Setup.exe](https://github.com/awuu/cambio/releases/latest)** and run it.
2. Click **Install**, then **Open Cambio**.

<p align="center"><img src="docs/img/setup.png" width="380" alt="The window of the Cambio installer"></p>

Already have Cambio? The same file updates it and keeps your accounts, notes and settings. Cambio also looks for a new version once a day and installs it when you click. Every update is signed, and a package with a wrong signature is rejected. To remove it, use Windows **Settings → Apps**. Your Claude accounts and chats stay.

GitHub builds this file from the code in this repository ([build script](.github/build.ps1), [workflow](.github/workflows/release.yml)). It has no paid publisher certificate, so Windows may show an “unknown publisher” warning. `SHA256SUMS.txt` next to it holds the checksum.

Prefer the source? Click **Code → Download ZIP** above, extract it and double-click **Install.cmd**.

<a id="privacy"></a>

## Privacy

- Cambio has no account, no ads and no tracking. You sign in only in the Claude window, so Cambio never sees your password.
- To show your limits, it reads the sign-in that Claude Desktop keeps on your computer. It uses it in memory only and sends it only to `api.anthropic.com`.
- Accounts, notes and settings stay in the `data` folder on your computer. The phone panel is off until you turn it on.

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
