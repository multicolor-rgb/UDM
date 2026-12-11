<div align="center">

# UDM — Universal Download Manager

**Pobieraj co tylko chcesz, gdzie tylko chcesz - byle na linuxie:D**  
**Download whatever you want, wherever you want - as long as it's on Linux :D**

[Polski](#polski) · [English](#english)

<img src="assets/screen.png" alt="UDM — menu główne" width="860">

</div>

---

## Polski

**UDM** to jeden skrypt Bash, który zbiera pobieranie gier i multimediów w jedno miejsce: interaktywne menu, wspólny katalog docelowy, zadania w tle i logi. Obsługuje Archive.org, GOG, Steam, Epic Games, Amazon Games, linki bezpośrednie, torrenty oraz wideo/audio przez `yt-dlp`.

### Możliwości

- **Archive.org** — pobieranie całych kolekcji przez `aria2c`, filtr nazw plików, szacowanie rozmiaru i kontrola wolnego miejsca.
- **GOG.com** — wyszukiwanie w bibliotece konta (`gogdl`), pobieranie rozpakowanych plików gry (gotowy folder), wybór systemu i języka.
- **Steam** — wyszukiwanie po tytule w sklepie lub bezpośrednio po AppID, pobieranie przez `steamcmd`.
- **Epic Games** — lista gier z konta (`legendary`) i instalacja.
- **Amazon Games** — lista gier z konta (`nile`) i instalacja.
- **Linki i torrenty** — `aria2c`, linki bezpośrednie, magnet, pliki `.torrent`, wsadowe listy URL.
- **Wideo i audio** — `yt-dlp` (YouTube, CDA i inne), MP4 lub MP3, konfigurowalna jakość.
- **Praca w tle** — sesje `tmux`, logi, podgląd na żywo, `status`, `log`, `stop`, `attach`.
- **Bezpieczne pobieranie** — wybór dysku z wolnym miejscem, ostrzeżenie o małej ilości miejsca, blokada `flock` przed dwoma pobraniami do tego samego katalogu.
- **PL / EN** — cały interfejs w dwóch językach, przełączany w menu (`j`) lub komendą.
- **Doctor** — pokazuje, czego brakuje, i podpowiada komendy instalacji.

### Wymagania

| Narzędzie | Wymagane | Do czego |
|---|---|---|
| `bash` ≥ 4, `python3` | **tak** | działanie skryptu |
| `tmux` | **tak** | pobieranie w tle i logi sesji |
| `aria2c` | **tak** | Archive.org, linki, torrenty |
| `yt-dlp` | opcjonalnie | wideo i MP3 |
| `ffmpeg` | opcjonalnie | scalanie strumieni i konwersja audio |
| `gogdl` | opcjonalnie | GOG (doinstalowany automatycznie do `~/.local/bin`) |
| `steamcmd` | opcjonalnie | Steam |
| `legendary` | opcjonalnie | Epic Games |
| `nile` | opcjonalnie | Amazon Games |
| `notify-send` | opcjonalnie | powiadomienia pulpitu |
| `flock` | opcjonalnie | blokada katalogu (bez niego działa, ale bez zabezpieczenia) |

Instalacja podstawy:

```bash
sudo apt update
sudo apt install bash python3 tmux aria2 ffmpeg libnotify-bin util-linux
```

### Automatyczna instalacja zależności

UDM nie wymaga ręcznego przygotowywania narzędzi — gdy czegoś brakuje, pyta w terminalu i po zgodzie instaluje:

- pakiety systemowe (`tmux`, `aria2c`, `ffmpeg`, `steamcmd`, ...) przez `apt`, `dnf`, `pacman`, `zypper` lub `apk` (potrzebne jest `sudo`),
- `yt-dlp`, `legendary`, `nile` przez `pipx`,
- `gogdl` jako binarkę z GitHuba do `~/.local/bin`.

`./UDM.sh doctor` pokazuje braki i również proponuje instalację. Jeśli narzędzie już istnieje (np. `gogdl` i logowanie z Heroic), UDM je wykorzysta.

Narzędzia dodatkowe (zalecany `pipx`):

```bash
sudo apt install pipx
pipx ensurepath
pipx install yt-dlp
pipx install legendary-gl
pipx install nile
```

**GOG:** `gogdl` jest pobierany automatycznie (binarka z GitHuba do `~/.local/bin`), a logowanie odbywa się w terminalu. Jeśli masz Heroic, UDM użyje jego `gogdl` i logowania.

Steam:

```bash
sudo add-apt-repository multiverse
sudo apt update
sudo apt install steamcmd
```

### Konta i logowanie

| Serwis | Komenda |
|---|---|
| GOG | UDM poprowadzi logowanie w terminalu (albo użyje logowania z Heroic) |
| Epic Games | `legendary auth` |
| Amazon Games | `nile auth --login` |
| Steam | login podajesz przy pierwszym pobieraniu (można zapisać w configu) |

### Instalacja UDM

```bash
git clone https://github.com/multicolor-rgb/UDM.git ~/UDM
cd ~/UDM
chmod +x UDM.sh
./UDM.sh
```

Opcjonalnie, jako komenda w `PATH`:

```bash
mkdir -p ~/.local/bin
ln -sf ~/UDM/UDM.sh ~/.local/bin/UDM
UDM
```

### Użycie

Tryb interaktywny:

```bash
./UDM.sh
```

Przykłady CLI:

```bash
./UDM.sh archive nasa                 # cała kolekcja z Archive.org
./UDM.sh archive nasa readme          # tylko pliki z "readme" w nazwie
./UDM.sh gog                          # wyszukiwarka biblioteki GOG
./UDM.sh gog 1234567890 windows pl   # rozpakowane pliki gry (system, język)
./UDM.sh steam 440 --bg               # Steam AppID w tle (tmux)
./UDM.sh epic                         # lista gier z konta Epic
./UDM.sh amazon                       # lista gier z konta Amazon
./UDM.sh aria https://example.com/plik.iso
./UDM.sh aria plik_z_linkami.txt      # pobieranie wsadowe
./UDM.sh yt "https://youtu.be/..." wideo
./UDM.sh yt "https://youtu.be/..." mp3
./UDM.sh --help                       # pełna lista komend
```

Zarządzanie zadaniami:

```bash
./UDM.sh status                       # aktywne sesje + wolne miejsce
./UDM.sh logi                         # lista logów
./UDM.sh log <sesja>                  # podgląd logu (na żywo, gdy trwa)
./UDM.sh stop <sesja|--wszystkie>     # zatrzymanie zadań
./UDM.sh attach <sesja>               # podłączenie do sesji tmux
./UDM.sh doctor                       # diagnostyka narzędzi
```

### Katalogi docelowe

Wszystko ląduje w `MOUNT_POINT` (domyślnie `~/Pobieracz`):

```
MOUNT_POINT/
├── gry-archive/
├── gry-gog/
├── gry-steam/
├── gry-epic/
├── gry-amazon/
├── pobrane-linki/
├── media-yt/
│   ├── wideo/
│   └── mp3/
└── logi/
```

### Konfiguracja

Plik `~/.config/udm/config.env` (edytuj przez `./UDM.sh config`):

| Klucz | Domyślnie | Znaczenie |
|---|---|---|
| `MOUNT_POINT` | `~/Pobieracz` | główny katalog zapisu |
| `MIN_FREE_GB` | `5` | ostrzeżenie poniżej tylu GB wolnego miejsca |
| `DOMYSLNIE_BG` | `n` | domyślna odpowiedź na pytanie o tło (`t`/`n`) |
| `YT_QUALITY` | `best` | `best`, `1080`, `720`, `480`, `360` |
| `ARIA_CONN` | `16` | liczba połączeń aria2c |
| `STEAM_USER` | — | zapamiętany login Steam |
| `GOGDL_BIN` | — | ścieżka do gogdl (nadpisuje auto-wykrywanie) |
| `GOG_AUTH_FILE` | — | plik logowania GOG (nadpisuje auto-wykrywanie) |
| `JEZYK` | `pl` | język interfejsu: `pl` / `en` |

### Język

```bash
./UDM.sh jezyk en
./UDM.sh jezyk pl
```

W menu wystarczy `j`. Wybór zapisuje się w konfiguracji.

### Uwagi

- Pobieraj tylko treści, do których masz prawa i których regulaminy na to pozwalają.
- Logi sesji tła zostają w `MOUNT_POINT/logi/`.
- Skrypt działa na Linuksie; wymaga Basha 4+ (tablice asocjacyjne).

---

## English

**UDM** is a single Bash script that brings game and media downloading together in one place: an interactive menu, one shared destination, background jobs and logs. It supports Archive.org, GOG, Steam, Epic Games, Amazon Games, direct links, torrents, and video/audio via `yt-dlp`.

### Features

- **Archive.org** — download whole collections via `aria2c`, filter file names, estimate size and check free space.
- **GOG.com** — search your account library (`gogdl`), download unpacked game files (ready folder), choose OS and language.
- **Steam** — search the store by title or use an AppID directly, download with `steamcmd`.
- **Epic Games** — list games on your account (`legendary`) and install.
- **Amazon Games** — list games on your account (`nile`) and install.
- **Links and torrents** — `aria2c`, direct URLs, magnets, `.torrent` files, batch URL lists.
- **Video and audio** — `yt-dlp` (YouTube, CDA and more), MP4 or MP3, configurable quality.
- **Background jobs** — `tmux` sessions, logs, live preview, `status`, `log`, `stop`, `attach`.
- **Safe downloads** — disk picker with free space, low-space warning, `flock` guard against two downloads into the same directory.
- **PL / EN** — the whole interface in two languages, switched in the menu (`j`) or via command.
- **Doctor** — shows what is missing and how to install it.

### Requirements

| Tool | Required | Purpose |
|---|---|---|
| `bash` ≥ 4, `python3` | **yes** | run the script |
| `tmux` | **yes** | background downloads and session logs |
| `aria2c` | **yes** | Archive.org, links, torrents |
| `yt-dlp` | optional | video and MP3 |
| `ffmpeg` | optional | stream merging and audio conversion |
| `gogdl` | optional | GOG (installed automatically into `~/.local/bin`) |
| `steamcmd` | optional | Steam |
| `legendary` | optional | Epic Games |
| `nile` | optional | Amazon Games |
| `notify-send` | optional | desktop notifications |
| `flock` | optional | directory lock (works without it, just unprotected) |

Base install:

```bash
sudo apt update
sudo apt install bash python3 tmux aria2 ffmpeg libnotify-bin util-linux
```

### Automatic dependency installation

UDM does not require manual tool setup — when something is missing it asks in the terminal and installs it after confirmation:

- system packages (`tmux`, `aria2c`, `ffmpeg`, `steamcmd`, ...) via `apt`, `dnf`, `pacman`, `zypper` or `apk` (requires `sudo`),
- `yt-dlp`, `legendary`, `nile` via `pipx`,
- `gogdl` as a GitHub binary into `~/.local/bin`.

`./UDM.sh doctor` lists what is missing and also offers installation. If a tool already exists (e.g. `gogdl` and the login from Heroic), UDM will use it.

Extra tools (recommended `pipx`):

```bash
sudo apt install pipx
pipx ensurepath
pipx install yt-dlp
pipx install legendary-gl
pipx install nile
```

**GOG:** `gogdl` is downloaded automatically (a GitHub binary into `~/.local/bin`), and login happens in the terminal. If you have Heroic, UDM will use its `gogdl` and login.

Steam:

```bash
sudo add-apt-repository multiverse
sudo apt update
sudo apt install steamcmd
```

### Accounts and login

| Service | Command |
|---|---|
| GOG | UDM walks you through the login in the terminal (or uses the Heroic login) |
| Epic Games | `legendary auth` |
| Amazon Games | `nile auth --login` |
| Steam | you are asked at the first download (can be saved in config) |

### Installing UDM

```bash
git clone https://github.com/multicolor-rgb/UDM.git ~/UDM
cd ~/UDM
chmod +x UDM.sh
./UDM.sh
```

Optional, as a command in `PATH`:

```bash
mkdir -p ~/.local/bin
ln -sf ~/UDM/UDM.sh ~/.local/bin/UDM
UDM
```

### Usage

Interactive mode:

```bash
./UDM.sh
```

CLI examples:

```bash
./UDM.sh archive nasa                 # whole Archive.org collection
./UDM.sh archive nasa readme          # only files with "readme" in the name
./UDM.sh gog                          # GOG library search
./UDM.sh gog 1234567890 windows pl   # unpacked game files (OS, language)
./UDM.sh steam 440 --bg               # Steam AppID in the background (tmux)
./UDM.sh epic                         # Epic account game list
./UDM.sh amazon                       # Amazon account game list
./UDM.sh aria https://example.com/file.iso
./UDM.sh aria links.txt               # batch download
./UDM.sh yt "https://youtu.be/..." wideo
./UDM.sh yt "https://youtu.be/..." mp3
./UDM.sh --help                       # full command list
```

Job management:

```bash
./UDM.sh status                       # active sessions + free space
./UDM.sh logi                         # list logs
./UDM.sh log <session>                # view a log (live while running)
./UDM.sh stop <session|--wszystkie>   # stop jobs
./UDM.sh attach <session>             # attach to a tmux session
./UDM.sh doctor                       # tool diagnostics
```

### Destination layout

Everything goes under `MOUNT_POINT` (default `~/Pobieracz`):

```
MOUNT_POINT/
├── gry-archive/
├── gry-gog/
├── gry-steam/
├── gry-epic/
├── gry-amazon/
├── pobrane-linki/
├── media-yt/
│   ├── wideo/
│   └── mp3/
└── logi/
```

### Configuration

File `~/.config/udm/config.env` (edit with `./UDM.sh config`):

| Key | Default | Meaning |
|---|---|---|
| `MOUNT_POINT` | `~/Pobieracz` | main destination directory |
| `MIN_FREE_GB` | `5` | warn below this many GB free |
| `DOMYSLNIE_BG` | `n` | default answer to the background prompt (`t`/`n`) |
| `YT_QUALITY` | `best` | `best`, `1080`, `720`, `480`, `360` |
| `ARIA_CONN` | `16` | aria2c connection count |
| `STEAM_USER` | — | remembered Steam login |
| `GOGDL_BIN` | — | path to gogdl (overrides auto-detection) |
| `GOG_AUTH_FILE` | — | GOG login file (overrides auto-detection) |
| `JEZYK` | `pl` | interface language: `pl` / `en` |

### Language

```bash
./UDM.sh jezyk en
./UDM.sh jezyk pl
```

In the menu just press `j`. The choice is saved in the config.

### Notes

- Download only content you have the rights to and that the services allow.
- Background session logs stay in `MOUNT_POINT/logi/`.
- Linux only; requires Bash 4+ (associative arrays).
