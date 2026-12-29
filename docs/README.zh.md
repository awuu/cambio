<div align="center">

<a href="../README.md">English</a> · <a href="README.pl.md">Polski</a> · <a href="README.ru.md">Русский</a> · <b>中文</b>

<img src="img/banner.png" alt="Cambio">

### 在一个地方管理所有 Claude Code 账户、用量限额和对话。适用于 Windows。

![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-0A84FF?style=flat-square) ![PowerShell](https://img.shields.io/badge/PowerShell-5.1-5391FE?style=flat-square) ![Node.js](https://img.shields.io/badge/Node.js-22%2B-3BA55D?style=flat-square) [![MIT](https://img.shields.io/badge/MIT-D97757?style=flat-square)](../LICENSE)

**Cambio 将多个 Claude 账户连接在一起，并共用同一份对话列表。**
当一个账户的限额用完时，切换到另一个账户，在同一个对话中继续工作。无需复制，也无需退出再登录。

你随时可以看到每个账户的 5 小时限额和每周限额还剩多少。Cambio 会在限额用完之前提醒你，也可以在 Claude 写完后自动切换。Claude 完成工作时它也会通知你，不必一直盯着窗口。

<a href="#install">安装</a> · <a href="#accounts">账户</a> · <a href="#summary">汇总</a> · <a href="#limits">限额和通知</a> · <a href="#phone">手机面板</a> · <a href="#island">灵动岛</a> · <a href="#find">搜索和切换</a> · <a href="#chats">对话</a> · <a href="#themes">你的语言和颜色</a> · <a href="#safe">备份和报告</a> · <a href="#privacy">隐私</a> · <a href="#faq">常见问题</a> · <a href="#contribute">参与贡献</a> · <a href="../LICENSE">MIT</a>

<table><tr>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/accounts-light.png"><img src="img/accounts-dark.png" alt="账户"></picture><br><b>账户</b><br><sub>查看每个账户的 5 小时和每周限额。一键切换，对话随你保留。<br><a href="img/accounts-dark.png">查看原图</a></sub><a id="accounts"></a></td>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/summary-light.png"><img src="img/summary-dark.png" alt="汇总"></picture><br><b>汇总</b><br><sub>按天、模型和对话显示令牌数和 API 价格费用，可查看单个或所有账户，可导出 PDF。<br><a href="img/summary-dark.png">查看原图</a></sub><a id="summary"></a></td>
</tr></table>

<img src="img/tabs.gif" alt="每个标签页都能立即打开">
<br><sub><b>每个标签页都能立即打开</b></sub>

</div>

<a id="features"></a>

## 功能

<a id="limits"></a>

### 限额和通知

<table><tr>
<td width="50%" align="center" valign="top"><img src="img/limit.png" alt="限额用完之前"><br><b>限额用完之前</b><br><sub>达到 80%、90% 或 95% 时，红色通知会告诉你哪个账户还有剩余限额。点击一下即可切换，对话会保留。</sub></td>
<td width="50%" align="center" valign="top"><img src="img/finished.png" alt="Claude 已完成"><br><b>Claude 已完成</b><br><sub>正在使用其他窗口？当 Claude 完成较长的回答或等待你回复时，Cambio 会通知你。点击一下即可打开对话。</sub></td>
</tr><tr>
<td width="50%" align="center" valign="top"><img src="img/tray.png" alt="限额一目了然"><br><b>限额一目了然</b><br><sub>将鼠标移到时钟旁的 Cambio 图标上，即可看到所有账户、两种限额和今天的费用。点击账户即可切换。</sub></td>
<td width="50%" align="center" valign="top"><img src="img/notifications.png" alt="通知由你选择"><br><b>通知由你选择</b><br><sub>达到限额时可以不处理、发送通知，或让 Cambio 自动切换。每种通知都可以单独开关。<br><a href="img/notifications.png">查看原图</a></sub></td>
</tr></table>

**自动切换**会等 Claude 写完，并给你 20 秒时间取消。用完的限额重置时，你也会收到通知。

**自定义顺序：**设置一个账户用完后切换到哪个账户。Cambio 会跳过已用 80% 或以上的账户；如果全部如此，则选择剩余最多的账户。

**Chrome 跟随账户：** Claude 扩展只有与 Claude 使用同一账户时才能工作。为每个账户设置一次专用的 Chrome 个人资料，切换时 Cambio 会打开对应的那个。它不会触碰你的密码或 Cookie。

**被中断的工作：**如果在 Claude 书写时切换账户，Cambio 会正常关闭它，让它能在另一个账户中继续工作。如果某个对话两分钟内没有恢复，Cambio 会显示它，点击一下即可打开。

**预留额度：**为紧急事务预留 10%、20% 或 30% 的额度，开始使用时 Cambio 会提醒你。

**额度被谁用掉了？**5 小时额度突然上升时，Cambio 会显示是哪个对话造成的。

**声音和合并：**“完成”和“等待”可使用不同的声音。多个对话同时完成时合并为一条通知。

<a id="phone"></a>

### 手机面板

<div align="center"><img src="img/phone.png" alt="手机面板"></div>

在手机上查看相同的账户、限额、图表、排行和对话列表。添加到主屏幕后，它会像应用一样打开。面板中的账户和设置仅供查看，无法从中切换。

- **正在工作：**查看哪些对话正在工作、已工作多久、在做什么，以及有多少代理在协助。等待你回复的对话会有标记。电脑上的“账户”页也有相同的列表。
- **在家庭 Wi-Fi 中：**设置 → 面板和手机 → 本网络，然后扫描二维码。不需要服务器。
- **在任何地方：**用 Docker 在你自己的服务器上运行。参见 [app/docker/README.md](../app/docker/README.md)。
- **手机通知：**限额即将用完时，以及 Claude 完成或等待回复而电脑前一分钟无人时，由服务器发送。需要使用带 HTTPS 的服务器版本。
- **手机上的对话：**Cambio 会列出已开启 Remote Control 的对话，你可以在 Claude 应用中打开。
- **iPhone 小组件：**三种尺寸，内容各不相同：使用中的账户、所有账户，或工作中的对话加账户和 token。在面板中打开“设置”→“小组件”，选择背景、照片和颜色，再把生成的代码粘贴到免费应用 [Scriptable](https://scriptable.app)。iOS 大约每十几分钟刷新一次小组件。

<div align="center"><img src="img/widgets.png" width="760" alt="iPhone 小组件"></div>

<a id="island"></a>

### 灵动岛

屏幕顶部的黑色小岛。将鼠标移上去即可打开这些标签页：

<div align="center"><img src="img/island.gif" alt="灵动岛"></div>

- 当前账户的**限额、对话和用量**
- **笔记和剪贴板历史**，保存在你的电脑上，其中剪贴板历史经过加密
- **音乐**：封面和播放控制
- **系统负载和电池**：鼠标、键盘和耳机的电量
- **快捷控制**：Wi-Fi、蓝牙和亮度

可以固定在屏幕边缘、悬浮显示或缩成一条线。显示哪些标签页由你选择。全屏播放视频时会自动隐藏。

<a id="find"></a>

### 在任何程序中搜索和切换

<table><tr>
<td width="50%" align="center" valign="top"><img src="img/search.png" alt="搜索全部 · Ctrl+Alt+F"><br><b>搜索全部 · Ctrl+Alt+F</b><br><sub>在一个输入框中搜索账户、对话、设置、笔记和剪贴板，也可以搜索对话内容。</sub></td>
<td width="50%" align="center" valign="top"><img src="img/switch.png" alt="切换账户 · Ctrl+Alt+K"><br><b>切换账户 · Ctrl+Alt+K</b><br><sub>输入一两个字母后按 Enter。切换前可以看到每个账户的限额。</sub></td>
</tr></table>

<a id="chats"></a><a id="rank"></a>

### 对话

<table><tr>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/chats-light.png"><img src="img/chats-dark.png" alt="所有对话在同一列表"></picture><br><b>所有对话在同一列表</b><br><sub>所有账户的对话顺序一致。可以搜索、置顶、重命名、归档、标记颜色和分文件夹。<br><a href="img/chats-dark.png">查看原图</a></sub></td>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/ranking-light.png"><img src="img/ranking-dark.png" alt="排行"></picture><br><b>排行</b><br><sub>并排显示最大的对话、模型和日期。<br><a href="img/ranking-dark.png">查看原图</a></sub></td>
</tr><tr>
<td width="50%" align="center" valign="top"><img src="img/timeline.png" alt="项目时间线"><br><b>项目时间线</b><br><sub>汇总项目中所有对话，显示何时完成了什么。<br><a href="img/timeline.png">查看原图</a></sub></td>
<td width="50%" align="center" valign="top"><img src="img/compare.png" alt="比较两个副本"><br><b>比较两个副本</b><br><sub>查看一个对话副本中有哪些内容是另一个没有的，然后归档多余的副本。<br><a href="img/compare.png">查看原图</a></sub></td>
</tr></table>

- **总结**较长的对话，或不打开 Claude 直接**预览**
- **提醒：**Cambio 会在你选择的时间提醒你回到对话
- **导出**对话为网页或 Markdown
- 按项目**自动分文件夹**
- **备注：**为对话写一句话，例如上次进行到哪里
- **项目文件夹：**从对话菜单在 Windows 资源管理器中打开
- **已保存的筛选：**一键应用文件夹、时间段和搜索
- **撤销：**10 秒内可撤销归档或重命名

<a id="rtk"></a>

### 用 RTK 节省 token

[RTK](https://github.com/rtk-ai/rtk) 是一款独立的免费程序（Apache 2.0），会在 Claude 读取之前缩短命令输出。RTK 标签页按所选时间段和命令显示节省的 token。如果没有安装，Cambio 会从作者处下载、核对校验和并连接到 Claude Code。一键即可移除。数据是 RTK 自己的估算，只涵盖命令输出。

<div align="center"><img src="img/rtk.png" width="760" alt="RTK 标签页"></div>

<a id="themes"></a>

### 你的语言和颜色

支持英语、波兰语、俄语和中文。深色和浅色主题，六种颜色。每个账户都可以设置照片，或表情符号和颜色。

<div align="center"><img src="img/themes.gif" alt="你的语言和颜色"></div>

<div align="center"><img src="img/badge.png" width="640" alt="账户的表情符号和颜色"><br><sub><b>账户的表情符号和颜色</b></sub></div>

<a id="safe"></a>

### 备份和报告

<table><tr>
<td align="center" valign="top"><img src="img/backup.png" alt="备份和报告"><br><b>备份和报告</b><br><sub>手动或每周备份，可选择是否包含对话内容，并可从文件恢复，也可在另一台电脑上恢复。每周一生成 PDF 用量报告。<br><a href="img/backup.png">查看原图</a></sub></td>
</tr></table>

### 更多

- **其他智能体：**与 Claude 一起显示 Codex、OpenCode 和 Antigravity
- **隐藏数据：**账户页上的眼睛图标会遮住账户名称、邮箱和对话标题，电脑和手机都有。截图时很方便
- **锁定：**使用 PIN 或 Windows Hello，默认关闭
- **保持唤醒：**接通电源时，Claude 工作期间电脑不会休眠
- **教程：**首次启动时带你了解各项功能
- **这是哪个账户？**Claude 窗口顶部显示账户名称和颜色，同时打开两个账户时会提醒
- **文字大小：**三种大小
- **报告问题：**生成不含账户、邮箱、对话名称和文件夹的说明，由你检查并自行发送

<a id="install"></a>

## 安装

需要 Windows 10 或 11。如果缺少 [Node.js](https://nodejs.org) 22 或更高版本，安装程序会自动添加，仅供 Cambio 使用。切换账户还需要 [Claude Desktop](https://claude.ai/download)，可以稍后安装。

1. 下载 **[Cambio-Setup.exe](https://github.com/awuu/cambio/releases/latest)** 并运行。
2. 点击 **安装**，然后点击 **打开 Cambio**。

<p align="center"><img src="img/setup.png" width="380" alt="Cambio 安装程序窗口"></p>

已经安装了 Cambio？同一个文件会更新它，并保留你的账户、笔记和设置。Cambio 也会每天检查一次新版本，点击后即可安装。每个更新都有签名，签名错误的安装包会被拒绝。要卸载，请打开 Windows 的 **设置 → 应用**。你的 Claude 账户和对话都会保留。

该文件由 GitHub 根据本仓库的代码构建（[脚本](../.github/build.ps1)、[流程](../.github/workflows/release.yml)）。它没有付费的发布者证书，因此 Windows 可能会提示“未知发布者”。旁边的 `SHA256SUMS.txt` 提供校验和。

更想用源代码？点击上方的 **Code → Download ZIP**，解压后双击 **Install.cmd**。

<a id="privacy"></a>

## 隐私

- Cambio 没有账户、广告或跟踪。你只在 Claude 窗口中登录，因此 Cambio 看不到你的密码。
- 为了显示限额，它会读取 Claude Desktop 保存在你电脑上的登录信息。该信息只在内存中使用，并且只发送到 `api.anthropic.com`。
- 账户、笔记和设置保存在你电脑的 `data` 文件夹中。手机面板默认关闭。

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
