<div align="center">

<a href="../README.md">English</a> · <a href="README.pl.md">Polski</a> · <a href="README.ru.md">Русский</a> · <b>中文</b>

<img src="img/banner.png" alt="Cambio">

### 在一个地方管理所有 Claude Code 账户、用量限额和对话。适用于 Windows。

![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-0A84FF?style=flat-square) ![PowerShell](https://img.shields.io/badge/PowerShell-5.1-5391FE?style=flat-square) ![Node.js](https://img.shields.io/badge/Node.js-22%2B-3BA55D?style=flat-square) [![MIT](https://img.shields.io/badge/MIT-D97757?style=flat-square)](../LICENSE)

**Cambio 将多个 Claude 账户连接在一起，并共用同一份对话列表。**
当一个账户的限额用完时，切换到另一个账户，在同一个对话中继续工作。无需复制，也无需退出再登录。

你随时可以看到每个账户的 5 小时限额和每周限额还剩多少。Cambio 会在限额用完之前提醒你，也可以在 Claude 写完后自动切换。Claude 完成工作时它也会通知你，不必一直盯着窗口。

<a href="#install">安装</a> · <a href="#accounts">账户</a> · <a href="#limits">限额和通知</a> · <a href="#island">灵动岛</a> · <a href="#summary">汇总</a> · <a href="#chats">对话</a> · <a href="#themes">你的语言和颜色</a> · <a href="#privacy">隐私</a> · <a href="#phone">手机面板</a> · <a href="#faq">常见问题</a> · <a href="#contribute">参与贡献</a> · <a href="../LICENSE">MIT</a>

<table><tr>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/accounts-light.png"><img src="img/accounts-dark.png" alt="账户"></picture><br><b>账户</b><br><sub>查看每个账户的 5 小时和每周限额。一键切换，对话随你保留。<br><a href="img/accounts-dark.png">查看原图</a></sub><a id="accounts"></a></td>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/summary-light.png"><img src="img/summary-dark.png" alt="汇总"></picture><br><b>汇总</b><br><sub>按天、模型和对话显示令牌数和 API 价格费用，可导出 PDF。<br><a href="img/summary-dark.png">查看原图</a></sub><a id="summary"></a></td>
</tr></table>

<img src="img/tabs.gif" alt="每个标签页都能立即打开">
<br><sub><b>每个标签页都能立即打开</b></sub>

</div>

<a id="features"></a>

## 功能

<a id="limits"></a>

### 限额和通知

<table><tr>
<td width="50%" align="center" valign="top"><img src="img/tray.png" alt="限额一目了然"><br><b>限额一目了然</b><br><sub>将鼠标移到时钟旁的 Cambio 图标上，即可看到所有账户、两种限额和今天的费用。点击账户即可切换。</sub></td>
<td width="50%" align="center" valign="top"><img src="img/finished.png" alt="Claude 已完成"><br><b>Claude 已完成</b><br><sub>正在使用其他窗口？当 Claude 完成较长的回答或等待你回复时，Cambio 会通知你。点击一下即可打开对话。</sub></td>
</tr></table>

限额即将用完和重置时，你也会收到通知。达到限额时如何处理由你决定：不处理、发送通知，或自动切换（有 20 秒可以取消）。

<a id="island"></a>

### 灵动岛

屏幕顶部的黑色小岛。将鼠标移上去即可查看限额、对话、笔记、剪贴板、系统负载、电池和快捷控制。

<div align="center"><img src="img/island.gif" alt="灵动岛"></div>

<a id="chats"></a><a id="rank"></a>

<table><tr>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/chats-light.png"><img src="img/chats-dark.png" alt="对话"></picture><br><b>对话</b><br><sub>搜索、置顶、重命名、分文件夹、设置提醒、比较和导出。<br><a href="img/chats-dark.png">查看原图</a></sub></td>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/ranking-light.png"><img src="img/ranking-dark.png" alt="排行"></picture><br><b>排行</b><br><sub>并排显示最大的对话、模型和日期。<br><a href="img/ranking-dark.png">查看原图</a></sub></td>
</tr></table>

<a id="themes"></a>

### 你的语言和颜色

支持英语、波兰语、俄语和中文。深色和浅色主题，六种颜色。

<div align="center"><img src="img/themes.gif" alt="你的语言和颜色"></div>

### 更多

- 与 Claude 一起显示 Codex、OpenCode 和 Antigravity
- 按 Ctrl+Alt+F 搜索全部内容
- 备份和恢复
- 可选的 PIN 或 Windows Hello 锁定

<a id="install"></a>

## 安装

需要 Windows 10 或 11、[Claude Desktop](https://claude.ai/download) 和 [Node.js 22 或更高版本](https://nodejs.org)。

1. 下载 **[Cambio-Setup.exe](https://github.com/awuu/cambio/releases/latest)** 并运行。
2. 点击 **安装**，然后点击 **打开 Cambio**。

<p align="center"><img src="img/setup.png" width="380" alt="Cambio 安装程序窗口"></p>

已经安装了 Cambio？同一个文件会更新它，并保留你的账户、笔记和设置。要卸载，请打开 Windows 的 **设置 → 应用**。你的 Claude 账户和对话都会保留。

该文件由 GitHub 根据本仓库的代码构建（[脚本](../.github/build.ps1)、[流程](../.github/workflows/release.yml)）。它没有付费的发布者证书，因此 Windows 可能会提示“未知发布者”。旁边的 `SHA256SUMS.txt` 提供校验和。

更想用源代码？点击上方的 **Code → Download ZIP**，解压后双击 **Install.cmd**。

<a id="privacy"></a>

## 隐私

- Cambio 没有账户、广告或跟踪。你只在 Claude 窗口中登录，因此 Cambio 看不到你的密码。
- 为了显示限额，它会读取 Claude Desktop 保存在你电脑上的登录信息。该信息只在内存中使用，并且只发送到 `api.anthropic.com`。
- 账户、笔记和设置保存在你电脑的 `data` 文件夹中。手机面板默认关闭。

<a id="phone"></a>

## 手机面板

在手机上查看相同内容：通过家庭 Wi-Fi 扫描二维码，或使用你自己的 Docker 服务器。参见 [app/docker/README.md](../app/docker/README.md)（波兰语）。

<a id="faq"></a>

## 常见问题

<details>
<summary><b>这是 Anthropic 的官方应用吗？</b></summary>

不是。Cambio 是独立项目，并非由 Anthropic 制作、认可或支持。Claude 是 Anthropic 的商标。

</details>

<details>
<summary><b>可以使用吗？</b></summary>

请只使用你自己的账户，并先阅读 [Anthropic 条款](https://www.anthropic.com/legal/consumer-terms)。条款限制第三方工具使用 Claude 登录，为绕过限额而切换账户可能违反条款。使用风险自负。

</details>

<details>
<summary><b>为什么限额不再显示？</b></summary>

Cambio 从非官方地址读取限额，Anthropic 可能随时更改。

</details>

<details>
<summary><b>支持 Mac 或 Linux 吗？</b></summary>

暂不支持。

</details>

<a id="contribute"></a>

## 参与贡献

点击 **Fork** 获得自己的副本，修改后提交 pull request。

许可证：[MIT](../LICENSE)。可以使用、修改和分享。
