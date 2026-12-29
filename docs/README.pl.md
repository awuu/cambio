<div align="center">

<a href="../README.md">English</a> · <b>Polski</b> · <a href="README.ru.md">Русский</a> · <a href="README.zh.md">中文</a>

<img src="img/banner.png" alt="Cambio">

### Wszystkie konta Claude Code, limity i czaty w jednym miejscu. Na Windows.

![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-0A84FF?style=flat-square) ![PowerShell](https://img.shields.io/badge/PowerShell-5.1-5391FE?style=flat-square) ![Node.js](https://img.shields.io/badge/Node.js-22%2B-3BA55D?style=flat-square) [![MIT](https://img.shields.io/badge/MIT-D97757?style=flat-square)](../LICENSE)

**Cambio łączy kilka kont Claude i daje im jedną wspólną listę czatów.**
Gdy na jednym koncie kończy się limit, przełączasz się na drugie i pracujesz dalej w tym samym czacie. Bez kopiowania, bez wylogowywania i ponownego logowania.

Zawsze widzisz, ile limitu 5-godzinnego i tygodniowego zostało na każdym koncie. Cambio ostrzega, zanim limit się skończy, i może przełączyć konto samo, gdy Claude skończy pisać. Daje też znać, że Claude skończył pracę, więc nie musisz pilnować okna.

<a href="#install">Instalacja</a> · <a href="#accounts">Konta</a> · <a href="#summary">Podsumowanie</a> · <a href="#limits">Limity i powiadomienia</a> · <a href="#phone">Panel w telefonie</a> · <a href="#island">Dynamic island</a> · <a href="#find">Szukanie i przełączanie</a> · <a href="#chats">Czaty</a> · <a href="#themes">Twój język i kolory</a> · <a href="#safe">Kopia i raporty</a> · <a href="#privacy">Prywatność</a> · <a href="#faq">Pytania</a> · <a href="#contribute">Współpraca</a> · <a href="../LICENSE">MIT</a>

<table><tr>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/accounts-light.png"><img src="img/accounts-dark.png" alt="Konta"></picture><br><b>Konta</b><br><sub>Widzisz każde konto z limitem 5 godzin i tygodniowym. Przełączasz jednym kliknięciem, a czaty idą z Tobą.<br><a href="img/accounts-dark.png">Pełny rozmiar</a></sub><a id="accounts"></a></td>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/summary-light.png"><img src="img/summary-dark.png" alt="Podsumowanie"></picture><br><b>Podsumowanie</b><br><sub>Tokeny i koszt po cenach API: według dni, modeli i czatów, dla jednego konta albo wszystkich. Z zapisem do PDF.<br><a href="img/summary-dark.png">Pełny rozmiar</a></sub><a id="summary"></a></td>
</tr></table>

<img src="img/tabs.gif" alt="Każda zakładka otwiera się od razu">
<br><sub><b>Każda zakładka otwiera się od razu</b></sub>

</div>

<a id="features"></a>

## Funkcje

<a id="limits"></a>

### Limity i powiadomienia

<table><tr>
<td width="50%" align="center" valign="top"><img src="img/limit.png" alt="Zanim skończy się limit"><br><b>Zanim skończy się limit</b><br><sub>Przy 80, 90 albo 95% czerwone powiadomienie pokazuje, które konto ma jeszcze wolny limit. Jedno kliknięcie przełącza, a czaty zostają.</sub></td>
<td width="50%" align="center" valign="top"><img src="img/finished.png" alt="Claude skończył"><br><b>Claude skończył</b><br><sub>Pracujesz w innym oknie? Cambio powie Ci, gdy Claude skończy dłuższą odpowiedź albo czeka na Twoją. Jedno kliknięcie otwiera czat.</sub></td>
</tr><tr>
<td width="50%" align="center" valign="top"><img src="img/tray.png" alt="Limity od ręki"><br><b>Limity od ręki</b><br><sub>Najedź na ikonę Cambio obok zegara. Zobaczysz wszystkie konta, oba limity i dzisiejszy koszt. Kliknij konto, żeby się przełączyć.</sub></td>
<td width="50%" align="center" valign="top"><img src="img/notifications.png" alt="Sam wybierasz powiadomienia"><br><b>Sam wybierasz powiadomienia</b><br><sub>Przy limicie Cambio może nic nie robić, powiadomić Cię albo samo przełączyć konto. Każde powiadomienie włączysz i wyłączysz osobno.<br><a href="img/notifications.png">Pełny rozmiar</a></sub></td>
</tr></table>

**Automatyczne przełączanie** czeka, aż Claude skończy pisać, i daje 20 sekund na anulowanie. Dostaniesz też powiadomienie, gdy zużyty limit się odnowi.

**Twoja kolejność:** ustaw, na które konto przejść, gdy jedno się skończy. Cambio pomija konto zużyte w 80% lub więcej, a gdy wszystkie takie są, wybiera to z największym zapasem.

**Chrome idzie za kontem:** wtyczka Claude działa tylko na tym samym koncie co Claude. Raz ustawiasz każdemu kontu własny profil Chrome, a Cambio przy przełączeniu otwiera właściwy. Nie rusza haseł ani ciasteczek.

**Przerwana praca:** gdy przełączasz konto w trakcie pisania, Cambio zamyka Claude normalnie, dzięki czemu może on wrócić do pracy na drugim koncie. Jeśli czat nie wróci w ciągu dwóch minut, Cambio go pokaże i otworzysz go jednym kliknięciem.

**Rezerwa:** odłóż 10, 20 albo 30% limitu na pilne sprawy, a Cambio ostrzeże, gdy zaczniesz ją zużywać.

**Co zjadło limit?** Gdy limit 5 godzin nagle skoczy, Cambio pokaże, który czat go zużył.

**Dźwięki i łączenie:** osobny dźwięk dla „skończył” i „czeka”. Kilka czatów naraz trafia do jednego powiadomienia.

<a id="phone"></a>

### Panel w telefonie

<div align="center"><img src="img/phone.png" alt="Panel w telefonie"></div>

Te same konta, limity, wykresy, ranking i lista czatów w telefonie. Dodaj go do ekranu początkowego, a otworzy się jak aplikacja. Konta i ustawienia są tam tylko do podglądu, więc nikt ich z niego nie przełączy.

- **Teraz pracują:** widzisz, które czaty pracują, od jak dawna, co robią i ilu agentów im pomaga. Czat, który czeka na Ciebie, jest oznaczony. Ta sama lista jest na zakładce Konta w komputerze.
- **W domowym Wi-Fi:** Ustawienia → Panel i telefon → W tej sieci, potem zeskanuj kod QR. Serwer nie jest potrzebny.
- **Z każdego miejsca:** uruchom go na własnym serwerze w Dockerze. Zobacz [app/docker/README.md](../app/docker/README.md).
- **Powiadomienia na telefonie:** serwer wysyła je, gdy limit się kończy oraz gdy Claude skończy albo czeka, a od minuty nikogo nie ma przy komputerze. Wymagają wersji na serwerze z HTTPS.
- **Czaty w telefonie:** Cambio pokazuje czaty z włączonym Remote Control, które otworzysz w aplikacji Claude.
- **Widgety na iPhone:** trzy rozmiary, każdy z inną treścią: używane konto, wszystkie konta albo pracujące czaty z kontami i tokenami. W panelu wybierz Ustawienia → Widgety, ustaw tło, zdjęcie i kolory, a gotowy kod wklej do darmowej aplikacji [Scriptable](https://scriptable.app). iOS odświeża widgety co kilkanaście minut.

<div align="center"><img src="img/widgets.png" width="760" alt="Widgety na iPhone"></div>

<a id="island"></a>

### Dynamic island

Mała czarna wyspa u góry ekranu. Najedź na nią, żeby otworzyć zakładki:

<div align="center"><img src="img/island.gif" alt="Dynamic island"></div>

- **Limity, czaty i zużycie** używanego konta
- **Notatki i historia schowka**, trzymane na Twoim komputerze; historia schowka jest zaszyfrowana
- **Muzyka** z okładką i sterowaniem
- **Obciążenie komputera i baterie** myszki, klawiatury i słuchawek
- **Szybkie przełączniki** Wi-Fi, Bluetooth i jasności

Możesz ją przypiąć do krawędzi, ustawić jako pływającą albo zmniejszyć do kreski. Wybierasz też zakładki. Przy filmie na pełnym ekranie znika.

<a id="find"></a>

### Szukanie i przełączanie z każdego programu

<table><tr>
<td width="50%" align="center" valign="top"><img src="img/search.png" alt="Szukaj wszędzie · Ctrl+Alt+F"><br><b>Szukaj wszędzie · Ctrl+Alt+F</b><br><sub>Konta, czaty, ustawienia, notatki i schowek w jednym polu. Przeszuka też treść rozmów.</sub></td>
<td width="50%" align="center" valign="top"><img src="img/switch.png" alt="Przełącz konto · Ctrl+Alt+K"><br><b>Przełącz konto · Ctrl+Alt+K</b><br><sub>Wpisz literę lub dwie i naciśnij Enter. Przed przełączeniem widzisz limit każdego konta.</sub></td>
</tr></table>

<a id="chats"></a><a id="rank"></a>

### Czaty

<table><tr>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/chats-light.png"><img src="img/chats-dark.png" alt="Wszystkie czaty na jednej liście"></picture><br><b>Wszystkie czaty na jednej liście</b><br><sub>Czaty ze wszystkich kont w tej samej kolejności. Szukaj, przypinaj, zmieniaj nazwy, archiwizuj, oznaczaj kolorami i układaj w foldery.<br><a href="img/chats-dark.png">Pełny rozmiar</a></sub></td>
<td width="50%" align="center" valign="top"><picture><source media="(prefers-color-scheme: light)" srcset="img/ranking-light.png"><img src="img/ranking-dark.png" alt="Ranking"></picture><br><b>Ranking</b><br><sub>Największe czaty, modele i dni obok siebie.<br><a href="img/ranking-dark.png">Pełny rozmiar</a></sub></td>
</tr><tr>
<td width="50%" align="center" valign="top"><img src="img/timeline.png" alt="Oś czasu projektu"><br><b>Oś czasu projektu</b><br><sub>Co i kiedy zostało zrobione w projekcie, zebrane ze wszystkich jego czatów.<br><a href="img/timeline.png">Pełny rozmiar</a></sub></td>
<td width="50%" align="center" valign="top"><img src="img/compare.png" alt="Porównanie dwóch kopii"><br><b>Porównanie dwóch kopii</b><br><sub>Zobacz, co ma jedna kopia czatu, a czego nie ma druga, i schowaj zbędną w archiwum.<br><a href="img/compare.png">Pełny rozmiar</a></sub></td>
</tr></table>

- **Streszczenie** długiego czatu i **podgląd** bez otwierania Claude
- **Przypomnienia:** Cambio wróci z czatem o wybranej godzinie
- **Eksport** czatu do strony WWW albo Markdown
- **Automatyczne foldery** według projektu
- **Notatki:** jedno zdanie przy czacie, na przykład na czym skończyłeś
- **Folder projektu:** otworzysz go w Eksploratorze Windows z menu czatu
- **Zapisane filtry:** folder, okres i wyszukiwanie jednym kliknięciem
- **Cofnij:** 10 sekund na cofnięcie archiwizacji lub zmiany nazwy

<a id="rtk"></a>

### Oszczędzanie tokenów z RTK

[RTK](https://github.com/rtk-ai/rtk) to osobny, darmowy program (Apache 2.0), który skraca wyniki poleceń, zanim przeczyta je Claude. Zakładka RTK pokazuje, ile tokenów zaoszczędził w wybranym okresie i przy każdym poleceniu. Jeśli go nie masz, Cambio pobierze go od autorów, sprawdzi sumę kontrolną i podłączy do Claude Code. Usuniesz go jednym kliknięciem. Liczby to szacunek RTK i obejmują tylko wyniki poleceń.

<div align="center"><img src="img/rtk.png" width="760" alt="Zakładka RTK"></div>

<a id="themes"></a>

### Twój język i kolory

Polski, angielski, rosyjski i chiński. Ciemny i jasny motyw, sześć kolorów. Każde konto może mieć zdjęcie albo emoji i kolor.

<div align="center"><img src="img/themes.gif" alt="Twój język i kolory"></div>

<div align="center"><img src="img/badge.png" width="640" alt="Emoji i kolor konta"><br><sub><b>Emoji i kolor konta</b></sub></div>

<a id="safe"></a>

### Kopia i raporty

<table><tr>
<td align="center" valign="top"><img src="img/backup.png" alt="Kopia i raporty"><br><b>Kopia i raporty</b><br><sub>Kopia ręczna albo co tydzień, z treścią rozmów lub bez, i przywracanie z pliku, także na innym komputerze. Co poniedziałek raport zużycia w PDF.<br><a href="img/backup.png">Pełny rozmiar</a></sub></td>
</tr></table>

### Co jeszcze

- **Inni agenci:** Codex, OpenCode i Antigravity obok Claude
- **Ukrywanie danych:** oczko na zakładce Konta zasłania nazwy kont, e-maile i tytuły czatów, w komputerze i w telefonie. Przydaje się do zrzutów ekranu
- **Blokada** kodem PIN lub Windows Hello, domyślnie wyłączona
- **Bez usypiania:** komputer podłączony do prądu nie zaśnie, gdy Claude pracuje
- **Samouczek**, który oprowadza przy pierwszym uruchomieniu
- **Które to konto?** Nazwa i kolor konta u góry okna Claude i ostrzeżenie, gdy otwarte są dwa konta
- **Wielkość tekstu:** trzy rozmiary
- **Zgłoś błąd:** przygotowuje opis bez kont, e-maili, nazw czatów i folderów. Sprawdzasz go i wysyłasz samodzielnie

<a id="install"></a>

## Instalacja

Potrzebujesz Windows 10 lub 11. Jeśli nie masz [Node.js](https://nodejs.org) 22 lub nowszego, instalator sam go doda, tylko dla Cambio. Do przełączania kont potrzebujesz też [Claude Desktop](https://claude.ai/download), możesz go zainstalować później.

1. Pobierz **[Cambio-Setup.exe](https://github.com/awuu/cambio/releases/latest)** i uruchom.
2. Kliknij **Zainstaluj**, a potem **Otwórz Cambio**.

<p align="center"><img src="img/setup.png" width="380" alt="Okno instalatora Cambio"></p>

Masz już Cambio? Ten sam plik je zaktualizuje, a konta, notatki i ustawienia zostaną. Cambio samo też raz dziennie szuka nowej wersji i instaluje ją po kliknięciu. Każda aktualizacja jest podpisana, a paczka ze złym podpisem jest odrzucana. Usuniesz je w Windows: **Ustawienia → Aplikacje**. Konta Claude i czaty zostają.

Ten plik buduje GitHub z kodu w tym repozytorium ([skrypt](../.github/build.ps1), [przebieg](../.github/workflows/release.yml)). Nie ma płatnego certyfikatu wydawcy, więc Windows może ostrzec o „nieznanym wydawcy”. Obok leży `SHA256SUMS.txt` z sumą kontrolną.

Wolisz pliki źródłowe? Kliknij powyżej **Code → Download ZIP**, rozpakuj i kliknij dwa razy **Install.cmd**.

<a id="privacy"></a>

## Prywatność

- Cambio nie ma konta, reklam ani śledzenia. Logujesz się tylko w oknie Claude, więc Cambio nigdy nie widzi hasła.
- Żeby pokazać limity, odczytuje logowanie zapisane przez Claude Desktop na Twoim komputerze. Używa go tylko w pamięci i wysyła tylko do `api.anthropic.com`.
- Konta, notatki i ustawienia zostają w folderze `data` na Twoim komputerze. Panel w telefonie jest wyłączony, dopóki go nie włączysz.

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
