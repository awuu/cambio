<div align="center">

<a href="../README.md">English</a> · <b>Polski</b> · <a href="README.ru.md">Русский</a> · <a href="README.zh.md">中文</a>

<img src="img/banner.png" alt="Cambio">

### Wszystkie konta Claude Code, limity i czaty w jednym miejscu. Na Windows.

![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-0A84FF?style=flat-square) ![PowerShell](https://img.shields.io/badge/PowerShell-5.1-5391FE?style=flat-square) ![Node.js](https://img.shields.io/badge/Node.js-22%2B-3BA55D?style=flat-square) [![MIT](https://img.shields.io/badge/MIT-D97757?style=flat-square)](../LICENSE)

**Cambio łączy kilka kont Claude i daje im jedną wspólną listę czatów.**
Gdy na jednym koncie kończy się limit, przełączasz się na drugie i pracujesz dalej w tym samym czacie. Bez kopiowania, bez wylogowywania i ponownego logowania.

Zawsze widzisz, ile limitu 5-godzinnego i tygodniowego zostało na każdym koncie. Cambio ostrzega, zanim limit się skończy, i może przełączyć konto samo, gdy Claude skończy pisać. Daje też znać, że Claude skończył pracę, więc nie musisz pilnować okna.

<a href="#install">Instalacja</a> · <a href="#accounts">Konta</a> · <a href="#limits">Limity i powiadomienia</a> · <a href="#island">Dynamic island</a> · <a href="#summary">Podsumowanie</a> · <a href="#chats">Czaty</a> · <a href="#themes">Twój język i kolory</a> · <a href="#privacy">Prywatność</a> · <a href="#phone">Panel w telefonie</a> · <a href="#faq">Pytania</a> · <a href="#contribute">Współpraca</a> · <a href="../LICENSE">MIT</a>

<table><tr>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/accounts-light.png"><img src="img/accounts-dark.png" alt="Konta"></picture><br><b>Konta</b><br><sub>Widzisz każde konto z limitem 5 godzin i tygodniowym. Przełączasz jednym kliknięciem, a czaty idą z Tobą.<br><a href="img/accounts-dark.png">Pełny rozmiar</a></sub><a id="accounts"></a></td>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/summary-light.png"><img src="img/summary-dark.png" alt="Podsumowanie"></picture><br><b>Podsumowanie</b><br><sub>Tokeny i koszt po cenach API: według dni, modeli i czatów. Z zapisem do PDF.<br><a href="img/summary-dark.png">Pełny rozmiar</a></sub><a id="summary"></a></td>
</tr></table>

<img src="img/tabs.gif" alt="Każda zakładka otwiera się od razu">
<br><sub><b>Każda zakładka otwiera się od razu</b></sub>

</div>

<a id="features"></a>

## Funkcje

<a id="limits"></a>

### Limity i powiadomienia

<table><tr>
<td width="50%" align="center" valign="top"><img src="img/tray.png" alt="Limity od ręki"><br><b>Limity od ręki</b><br><sub>Najedź na ikonę Cambio obok zegara. Zobaczysz wszystkie konta, oba limity i dzisiejszy koszt. Kliknij konto, żeby się przełączyć.</sub></td>
<td width="50%" align="center" valign="top"><img src="img/finished.png" alt="Claude skończył"><br><b>Claude skończył</b><br><sub>Pracujesz w innym oknie? Cambio powie Ci, gdy Claude skończy dłuższą odpowiedź albo czeka na Twoją. Jedno kliknięcie otwiera czat.</sub></td>
</tr></table>

Powiadomienie dostaniesz też, gdy limit się kończy i gdy się odnowi. Wybierasz, co ma się stać przy limicie: nic, powiadomienie albo automatyczne przełączenie z 20 sekundami na anulowanie.

<a id="island"></a>

### Dynamic island

Mała czarna wyspa u góry ekranu. Najedź na nią, a zobaczysz limity, czaty, notatki, schowek, obciążenie komputera, baterie i szybkie przełączniki.

<div align="center"><img src="img/island.gif" alt="Dynamic island"></div>

<a id="chats"></a><a id="rank"></a>

<table><tr>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/chats-light.png"><img src="img/chats-dark.png" alt="Czaty"></picture><br><b>Czaty</b><br><sub>Szukaj, przypinaj, zmieniaj nazwy, układaj w foldery, ustawiaj przypomnienia, porównuj i eksportuj.<br><a href="img/chats-dark.png">Pełny rozmiar</a></sub></td>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/ranking-light.png"><img src="img/ranking-dark.png" alt="Ranking"></picture><br><b>Ranking</b><br><sub>Największe czaty, modele i dni obok siebie.<br><a href="img/ranking-dark.png">Pełny rozmiar</a></sub></td>
</tr></table>

<a id="themes"></a>

### Twój język i kolory

Polski, angielski, rosyjski i chiński. Ciemny i jasny motyw, sześć kolorów.

<div align="center"><img src="img/themes.gif" alt="Twój język i kolory"></div>

### Co jeszcze

- Codex, OpenCode i Antigravity obok Claude
- Szukanie wszędzie skrótem Ctrl+Alt+F
- Kopia zapasowa i przywracanie
- Opcjonalna blokada kodem PIN lub Windows Hello

<a id="install"></a>

## Instalacja

Potrzebujesz Windows 10 lub 11, [Claude Desktop](https://claude.ai/download) i [Node.js 22 lub nowszego](https://nodejs.org).

1. Pobierz **[Cambio-Setup.exe](https://github.com/awuu/cambio/releases/latest)** i uruchom.
2. Kliknij **Zainstaluj**, a potem **Otwórz Cambio**.

<p align="center"><img src="img/setup.png" width="380" alt="Okno instalatora Cambio"></p>

Masz już Cambio? Ten sam plik je zaktualizuje, a konta, notatki i ustawienia zostaną. Usuniesz je w Windows: **Ustawienia → Aplikacje**. Konta Claude i czaty zostają.

Ten plik buduje GitHub z kodu w tym repozytorium ([skrypt](../.github/build.ps1), [przebieg](../.github/workflows/release.yml)). Nie ma płatnego certyfikatu wydawcy, więc Windows może ostrzec o „nieznanym wydawcy”. Obok leży `SHA256SUMS.txt` z sumą kontrolną.

Wolisz pliki źródłowe? Kliknij powyżej **Code → Download ZIP**, rozpakuj i kliknij dwa razy **Install.cmd**.

<a id="privacy"></a>

## Prywatność

- Cambio nie ma konta, reklam ani śledzenia. Logujesz się tylko w oknie Claude, więc Cambio nigdy nie widzi hasła.
- Żeby pokazać limity, odczytuje logowanie zapisane przez Claude Desktop na Twoim komputerze. Używa go tylko w pamięci i wysyła tylko do `api.anthropic.com`.
- Konta, notatki i ustawienia zostają w folderze `data` na Twoim komputerze. Panel w telefonie jest wyłączony, dopóki go nie włączysz.

<a id="phone"></a>

## Panel w telefonie

Ten sam widok otworzysz w telefonie: przez domowe Wi-Fi kodem QR albo z własnego serwera w Dockerze. Zobacz [app/docker/README.md](../app/docker/README.md).

<a id="faq"></a>

## Pytania

<details>
<summary><b>Czy to oficjalna aplikacja Anthropic?</b></summary>

Nie. Cambio to niezależny projekt. Anthropic go nie tworzy, nie poleca i nie wspiera. Claude jest znakiem towarowym Anthropic.

</details>

<details>
<summary><b>Czy to dozwolone?</b></summary>

Używaj tylko własnych kont i najpierw przeczytaj [regulamin Anthropic](https://www.anthropic.com/legal/consumer-terms). Ogranicza on użycie logowania Claude przez zewnętrzne programy, a przełączanie kont w celu ominięcia limitów może go naruszać. Używasz Cambio na własne ryzyko.

</details>

<details>
<summary><b>Dlaczego limity przestały się pokazywać?</b></summary>

Cambio czyta je z nieoficjalnego adresu. Anthropic może go zmienić w każdej chwili.

</details>

<details>
<summary><b>Czy działa na Macu lub Linuksie?</b></summary>

Jeszcze nie.

</details>

<a id="contribute"></a>

## Współpraca

Kliknij **Fork**, żeby mieć własną kopię, zmień ją i otwórz pull request.

Licencja: [MIT](../LICENSE). Możesz używać, zmieniać i udostępniać.
