<div align="center">

<a href="../README.md">English</a> · <a href="README.pl.md">Polski</a> · <b>Русский</b> · <a href="README.zh.md">中文</a>

<img src="img/banner.png" alt="Cambio">

### Все аккаунты Claude Code, лимиты и чаты в одном месте. Для Windows.

![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-0A84FF?style=flat-square) ![PowerShell](https://img.shields.io/badge/PowerShell-5.1-5391FE?style=flat-square) ![Node.js](https://img.shields.io/badge/Node.js-22%2B-3BA55D?style=flat-square) [![MIT](https://img.shields.io/badge/MIT-D97757?style=flat-square)](../LICENSE)

**Cambio объединяет несколько аккаунтов Claude и даёт им один общий список чатов.**
Когда на одном аккаунте заканчивается лимит, переключитесь на другой и продолжайте в том же чате. Ничего не нужно копировать, не нужно выходить и входить заново.

Вы всегда видите, сколько 5-часового и недельного лимита осталось на каждом аккаунте. Cambio предупреждает, прежде чем лимит закончится, и может переключить аккаунт сам, когда Claude закончит писать. Он также сообщает, что Claude закончил работу, поэтому не нужно следить за окном.

<a href="#install">Установка</a> · <a href="#accounts">Аккаунты</a> · <a href="#limits">Лимиты и уведомления</a> · <a href="#island">Динамический остров</a> · <a href="#summary">Сводка</a> · <a href="#chats">Чаты</a> · <a href="#themes">Ваш язык и цвета</a> · <a href="#privacy">Приватность</a> · <a href="#phone">Панель в телефоне</a> · <a href="#faq">Вопросы</a> · <a href="#contribute">Участие</a> · <a href="../LICENSE">MIT</a>

<table><tr>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/accounts-light.png"><img src="img/accounts-dark.png" alt="Аккаунты"></picture><br><b>Аккаунты</b><br><sub>Каждый аккаунт с лимитом на 5 часов и на неделю. Переключение одним кликом, чаты остаются с вами.<br><a href="img/accounts-dark.png">Полный размер</a></sub><a id="accounts"></a></td>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/summary-light.png"><img src="img/summary-dark.png" alt="Сводка"></picture><br><b>Сводка</b><br><sub>Токены и стоимость по ценам API: по дням, моделям и чатам. Экспорт в PDF.<br><a href="img/summary-dark.png">Полный размер</a></sub><a id="summary"></a></td>
</tr></table>

<img src="img/tabs.gif" alt="Каждая вкладка открывается сразу">
<br><sub><b>Каждая вкладка открывается сразу</b></sub>

</div>

<a id="features"></a>

## Возможности

<a id="limits"></a>

### Лимиты и уведомления

<table><tr>
<td width="50%" align="center" valign="top"><img src="img/tray.png" alt="Лимиты с одного взгляда"><br><b>Лимиты с одного взгляда</b><br><sub>Наведите курсор на значок Cambio рядом с часами. Вы увидите все аккаунты, оба лимита и стоимость за сегодня. Нажмите на аккаунт, чтобы переключиться.</sub></td>
<td width="50%" align="center" valign="top"><img src="img/finished.png" alt="Claude закончил"><br><b>Claude закончил</b><br><sub>Работаете в другом окне? Cambio сообщит, когда Claude закончит длинный ответ или ждёт вашего. Один клик открывает чат.</sub></td>
</tr></table>

Уведомление придёт и тогда, когда лимит заканчивается и когда он обновляется. Вы решаете, что делать при лимите: ничего, уведомить или переключить автоматически, с 20 секундами на отмену.

<a id="island"></a>

### Динамический остров

Маленький чёрный остров вверху экрана. Наведите курсор, чтобы увидеть лимиты, чаты, заметки, буфер обмена, нагрузку, батареи и быстрые переключатели.

<div align="center"><img src="img/island.gif" alt="Динамический остров"></div>

<a id="chats"></a><a id="rank"></a>

<table><tr>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/chats-light.png"><img src="img/chats-dark.png" alt="Чаты"></picture><br><b>Чаты</b><br><sub>Поиск, закрепление, переименование, папки, напоминания, сравнение и экспорт.<br><a href="img/chats-dark.png">Полный размер</a></sub></td>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/ranking-light.png"><img src="img/ranking-dark.png" alt="Рейтинг"></picture><br><b>Рейтинг</b><br><sub>Самые большие чаты, модели и дни рядом.<br><a href="img/ranking-dark.png">Полный размер</a></sub></td>
</tr></table>

<a id="themes"></a>

### Ваш язык и цвета

Английский, польский, русский и китайский. Тёмная и светлая тема, шесть цветов.

<div align="center"><img src="img/themes.gif" alt="Ваш язык и цвета"></div>

### Ещё

- Codex, OpenCode и Antigravity рядом с Claude
- Поиск по всему: Ctrl+Alt+F
- Резервная копия и восстановление
- Блокировка PIN-кодом или Windows Hello по желанию

<a id="install"></a>

## Установка

Нужны Windows 10 или 11, [Claude Desktop](https://claude.ai/download) и [Node.js 22 или новее](https://nodejs.org).

1. Скачайте **[Cambio-Setup.exe](https://github.com/awuu/cambio/releases/latest)** и запустите.
2. Нажмите **Установить**, затем **Открыть Cambio**.

<p align="center"><img src="img/setup.png" width="380" alt="Окно установщика Cambio"></p>

Cambio уже установлен? Тот же файл обновит его, а аккаунты, заметки и настройки останутся. Удалить можно в Windows: **Параметры → Приложения**. Аккаунты Claude и чаты останутся.

Этот файл собирает GitHub из кода этого репозитория ([скрипт](../.github/build.ps1), [процесс](../.github/workflows/release.yml)). У него нет платного сертификата издателя, поэтому Windows может предупредить о «неизвестном издателе». Рядом лежит `SHA256SUMS.txt` с контрольной суммой.

Предпочитаете исходники? Нажмите **Code → Download ZIP** выше, распакуйте и дважды щёлкните **Install.cmd**.

<a id="privacy"></a>

## Приватность

- В Cambio нет аккаунта, рекламы и слежки. Вы входите только в окне Claude, поэтому Cambio не видит пароль.
- Чтобы показать лимиты, программа читает вход, который Claude Desktop хранит на вашем компьютере. Он используется только в памяти и отправляется только на `api.anthropic.com`.
- Аккаунты, заметки и настройки остаются в папке `data` на вашем компьютере. Панель в телефоне выключена, пока вы её не включите.

<a id="phone"></a>

## Панель в телефоне

Тот же вид в телефоне: через домашний Wi-Fi по QR-коду или с вашего сервера в Docker. См. [app/docker/README.md](../app/docker/README.md) (на польском).

<a id="faq"></a>

## Вопросы

<details>
<summary><b>Это официальное приложение Anthropic?</b></summary>

Нет. Cambio — независимый проект. Anthropic его не создаёт, не рекомендует и не поддерживает. Claude — товарный знак Anthropic.

</details>

<details>
<summary><b>Это разрешено?</b></summary>

Используйте только свои аккаунты и сначала прочитайте [условия Anthropic](https://www.anthropic.com/legal/consumer-terms). Они ограничивают использование входа Claude сторонними программами, а смена аккаунтов для обхода лимитов может их нарушать. Вы используете Cambio на свой риск.

</details>

<details>
<summary><b>Почему лимиты перестали отображаться?</b></summary>

Cambio читает их с неофициального адреса. Anthropic может изменить его в любой момент.

</details>

<details>
<summary><b>Работает ли на Mac или Linux?</b></summary>

Пока нет.

</details>

<a id="contribute"></a>

## Участие

Нажмите **Fork**, чтобы получить свою копию, измените её и откройте pull request.

Лицензия: [MIT](../LICENSE). Можно использовать, менять и распространять.
