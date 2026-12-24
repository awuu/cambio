<div align="center">

<a href="../README.md">English</a> · <a href="README.pl.md">Polski</a> · <b>Русский</b> · <a href="README.zh.md">中文</a>

<img src="img/banner.png" alt="Cambio">

### Все аккаунты Claude Code, лимиты и чаты в одном месте. Для Windows.

![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-0A84FF?style=flat-square) ![PowerShell](https://img.shields.io/badge/PowerShell-5.1-5391FE?style=flat-square) ![Node.js](https://img.shields.io/badge/Node.js-22%2B-3BA55D?style=flat-square) [![MIT](https://img.shields.io/badge/MIT-D97757?style=flat-square)](../LICENSE)

**Cambio объединяет несколько аккаунтов Claude и даёт им один общий список чатов.**
Когда на одном аккаунте заканчивается лимит, переключитесь на другой и продолжайте в том же чате. Ничего не нужно копировать, не нужно выходить и входить заново.

Вы всегда видите, сколько 5-часового и недельного лимита осталось на каждом аккаунте. Cambio предупреждает, прежде чем лимит закончится, и может переключить аккаунт сам, когда Claude закончит писать. Он также сообщает, что Claude закончил работу, поэтому не нужно следить за окном.

<a href="#install">Установка</a> · <a href="#accounts">Аккаунты</a> · <a href="#summary">Сводка</a> · <a href="#limits">Лимиты и уведомления</a> · <a href="#phone">Панель в телефоне</a> · <a href="#island">Динамический остров</a> · <a href="#find">Поиск и переключение</a> · <a href="#chats">Чаты</a> · <a href="#themes">Ваш язык и цвета</a> · <a href="#safe">Копия и сервер</a> · <a href="#privacy">Приватность</a> · <a href="#faq">Вопросы</a> · <a href="#contribute">Участие</a> · <a href="../LICENSE">MIT</a>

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
<td width="50%" align="center" valign="top"><img src="img/limit.png" alt="Прежде чем лимит закончится"><br><b>Прежде чем лимит закончится</b><br><sub>При 80, 90 или 95% красное уведомление покажет, на каком аккаунте ещё есть лимит. Один клик переключает, чаты остаются.</sub></td>
<td width="50%" align="center" valign="top"><img src="img/finished.png" alt="Claude закончил"><br><b>Claude закончил</b><br><sub>Работаете в другом окне? Cambio сообщит, когда Claude закончит длинный ответ или ждёт вашего. Один клик открывает чат.</sub></td>
</tr><tr>
<td width="50%" align="center" valign="top"><img src="img/tray.png" alt="Лимиты с одного взгляда"><br><b>Лимиты с одного взгляда</b><br><sub>Наведите курсор на значок Cambio рядом с часами. Вы увидите все аккаунты, оба лимита и стоимость за сегодня. Нажмите на аккаунт, чтобы переключиться.</sub></td>
<td width="50%" align="center" valign="top"><img src="img/notifications.png" alt="Вы выбираете уведомления"><br><b>Вы выбираете уведомления</b><br><sub>При лимите Cambio может ничего не делать, уведомить вас или само переключить аккаунт. Каждое уведомление включается отдельно.<br><a href="img/notifications.png">Полный размер</a></sub></td>
</tr></table>

**Автоматическое переключение** ждёт, пока Claude закончит писать, и даёт 20 секунд на отмену. Уведомление придёт и тогда, когда израсходованный лимит обновится.

<a id="phone"></a>

### Панель в телефоне

<div align="center"><img src="img/phone.png" alt="Панель в телефоне"></div>

Те же аккаунты, лимиты, графики, рейтинг и список чатов в телефоне. Добавьте панель на главный экран, и она откроется как приложение. Она только для просмотра: переключить или изменить что-либо из неё нельзя.

- **В домашнем Wi-Fi:** Настройки → Панель и телефон → В этой сети, затем отсканируйте QR-код. Сервер не нужен.
- **Из любого места:** запустите её на своём сервере в Docker. См. [app/docker/README.md](../app/docker/README.md) (на польском).
- **Уведомления на телефон:** сервер отправляет их, когда лимит заканчивается, а также когда Claude закончил или ждёт, а за компьютером уже минуту никого нет. Нужна версия на сервере с HTTPS.
- **Чаты в телефоне:** Cambio показывает чаты с включённым Remote Control, их можно открыть в приложении Claude.

<a id="island"></a>

### Динамический остров

Маленький чёрный остров вверху экрана. Наведите курсор, чтобы открыть вкладки:

<div align="center"><img src="img/island.gif" alt="Динамический остров"></div>

- **Лимиты, чаты и расход** текущего аккаунта
- **Заметки и история буфера обмена**, хранятся на вашем компьютере в зашифрованном виде
- **Музыка** с обложкой и управлением
- **Нагрузка системы и батареи** мыши, клавиатуры и наушников
- **Быстрые переключатели** Wi-Fi, Bluetooth и яркости

Остров можно закрепить у края, сделать плавающим или уменьшить до линии. Вкладки вы выбираете сами. При полноэкранном видео он скрывается.

<a id="find"></a>

### Поиск и переключение из любой программы

<table><tr>
<td width="50%" align="center" valign="top"><img src="img/search.png" alt="Поиск по всему · Ctrl+Alt+F"><br><b>Поиск по всему · Ctrl+Alt+F</b><br><sub>Аккаунты, чаты, настройки, заметки и буфер обмена в одном поле. Можно искать и в тексте бесед.</sub></td>
<td width="50%" align="center" valign="top"><img src="img/switch.png" alt="Сменить аккаунт · Ctrl+Alt+K"><br><b>Сменить аккаунт · Ctrl+Alt+K</b><br><sub>Введите одну-две буквы и нажмите Enter. Лимит каждого аккаунта виден до переключения.</sub></td>
</tr></table>

<a id="chats"></a><a id="rank"></a>

### Чаты

<table><tr>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/chats-light.png"><img src="img/chats-dark.png" alt="Все чаты в одном списке"></picture><br><b>Все чаты в одном списке</b><br><sub>Чаты всех аккаунтов в одном порядке. Поиск, закрепление, переименование, архив, цвета и папки.<br><a href="img/chats-dark.png">Полный размер</a></sub></td>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/ranking-light.png"><img src="img/ranking-dark.png" alt="Рейтинг"></picture><br><b>Рейтинг</b><br><sub>Самые большие чаты, модели и дни рядом.<br><a href="img/ranking-dark.png">Полный размер</a></sub></td>
</tr><tr>
<td width="50%" align="center" valign="top"><img src="img/timeline.png" alt="Хронология проекта"><br><b>Хронология проекта</b><br><sub>Что и когда сделано в проекте, собрано из всех его чатов.<br><a href="img/timeline.png">Полный размер</a></sub></td>
<td width="50%" align="center" valign="top"><img src="img/compare.png" alt="Сравнение двух копий"><br><b>Сравнение двух копий</b><br><sub>Посмотрите, чего нет в другой копии чата, и уберите лишнюю в архив.<br><a href="img/compare.png">Полный размер</a></sub></td>
</tr></table>

- **Краткое содержание** длинного чата и **просмотр** без открытия Claude
- **Напоминания:** Cambio вернёт вас к чату в выбранное время
- **Экспорт** чата в веб-страницу или Markdown
- **Автоматические папки** по проектам

<a id="themes"></a>

### Ваш язык и цвета

Английский, польский, русский и китайский. Тёмная и светлая тема, шесть цветов. У каждого аккаунта может быть фото или эмодзи с цветом.

<div align="center"><img src="img/themes.gif" alt="Ваш язык и цвета"></div>

<div align="center"><img src="img/badge.png" width="640" alt="Эмодзи и цвет аккаунта"><br><sub><b>Эмодзи и цвет аккаунта</b></sub></div>

<a id="safe"></a>

### Копия, отчёты и сервер

<table><tr>
<td width="50%" align="center" valign="top"><img src="img/backup.png" alt="Копия и отчёты"><br><b>Копия и отчёты</b><br><sub>Копия вручную или каждую неделю, с текстом бесед или без, и восстановление из файла. Каждый понедельник отчёт о расходе в PDF.<br><a href="img/backup.png">Полный размер</a></sub></td>
<td width="50%" align="center" valign="top"><img src="img/server.png" alt="Состояние вашего сервера"><br><b>Состояние вашего сервера</b><br><sub>Диск, память и работающие приложения на вашем сервере. Cambio предупредит, если мало места или у приложения проблема.<br><a href="img/server.png">Полный размер</a></sub></td>
</tr></table>

### Ещё

- **Другие агенты:** Codex, OpenCode и Antigravity рядом с Claude
- **Блокировка** PIN-кодом или Windows Hello, по умолчанию выключена
- **Без сна:** компьютер, подключённый к сети, не заснёт, пока Claude работает
- **Обучение** при первом запуске

<a id="install"></a>

## Установка

Нужна Windows 10 или 11. Если нет [Node.js](https://nodejs.org) 22 или новее, установщик добавит его сам, только для Cambio. Для переключения аккаунтов нужен также [Claude Desktop](https://claude.ai/download), его можно установить позже.

1. Скачайте **[Cambio-Setup.exe](https://github.com/awuu/cambio/releases/latest)** и запустите.
2. Нажмите **Установить**, затем **Открыть Cambio**.

<p align="center"><img src="img/setup.png" width="380" alt="Окно установщика Cambio"></p>

Cambio уже установлен? Тот же файл обновит его, а аккаунты, заметки и настройки останутся. Cambio также раз в день ищет новую версию и устанавливает её по клику. Каждое обновление подписано, а пакет с неверной подписью отклоняется. Удалить можно в Windows: **Параметры → Приложения**. Аккаунты Claude и чаты останутся.

Этот файл собирает GitHub из кода этого репозитория ([скрипт](../.github/build.ps1), [процесс](../.github/workflows/release.yml)). У него нет платного сертификата издателя, поэтому Windows может предупредить о «неизвестном издателе». Рядом лежит `SHA256SUMS.txt` с контрольной суммой.

Предпочитаете исходники? Нажмите **Code → Download ZIP** выше, распакуйте и дважды щёлкните **Install.cmd**.

<a id="privacy"></a>

## Приватность

- В Cambio нет аккаунта, рекламы и слежки. Вы входите только в окне Claude, поэтому Cambio не видит пароль.
- Чтобы показать лимиты, программа читает вход, который Claude Desktop хранит на вашем компьютере. Он используется только в памяти и отправляется только на `api.anthropic.com`.
- Аккаунты, заметки и настройки остаются в папке `data` на вашем компьютере. Панель в телефоне выключена, пока вы её не включите.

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
