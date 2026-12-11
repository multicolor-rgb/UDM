#!/usr/bin/env bash
# ==============================================================================
# UDM (Universal Download Manager) - pobieracz gier i multimediów
# Uniwersalny menedżer pobierania gier i multimediów dla systemu Linux
# Obsługa: Archive.org, GOG (gogdl), Steam (steamcmd), Epic Games (legendary),
#          Amazon Games (nile), aria2c oraz wideo/audio (yt-dlp / CDA)
# ==============================================================================

set -o pipefail

# Absolutna ścieżka do tego skryptu (tmux uruchamia go ponownie w tle)
SELF="$(readlink -f "${BASH_SOURCE[0]}")"
NAZWA="$(basename "$SELF")"

# gogdl (pobierany) i narzędzia z pipx lądują w ~/.local/bin
case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) PATH="$HOME/.local/bin:$PATH" ;;
esac
export PATH

# --- KOLORY ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

# --- KONFIGURACJA DYSKU / KATALOGU DOCELOWEGO ---
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/udm"
CONFIG_FILE="$CONFIG_DIR/config.env"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/udm"
mkdir -p "$CONFIG_DIR" "$STATE_DIR"

if [ -f "$CONFIG_FILE" ]; then
    # shellcheck disable=SC1090
    source "$CONFIG_FILE"
fi

# --- WARTOŚCI DOMYŚLNE KONFIGURACJI (nadpisywane z config.env) ---
MIN_FREE_GB="${MIN_FREE_GB:-5}"
DOMYSLNIE_BG="${DOMYSLNIE_BG:-n}"
YT_QUALITY="${YT_QUALITY:-best}"
ARIA_CONN="${ARIA_CONN:-16}"
STEAM_USER="${STEAM_USER:-}"
GOGDL_BIN="${GOGDL_BIN:-}"
GOG_AUTH_FILE="${GOG_AUTH_FILE:-}"

# --- JĘZYK INTERFEJSU / UI LANGUAGE ---
JEZYK="${JEZYK:-pl}"
case "$JEZYK" in
    en|EN|english|English) JEZYK="en" ;;
    *) JEZYK="pl" ;;
esac
export POB_LANG="$JEZYK"

slownik_pl() {
    cat << 'SLOWNIK_PL'
msg.error@@BŁĄD
msg.warning@@UWAGA
disk.title@@=== WYBÓR DYSKU / KATALOGU DOCELOWEGO ===
disk.badpath@@Brak uprawnień lub niepoprawna ścieżka: {0}
disk.saved@@Zapisano nowy katalog główny: {0}
check.disk@@Katalog docelowy {0} jest niedostępny lub brak uprawnień zapisu!
space.low@@Za mało miejsca: potrzeba ~{0} GB, wolne {1} GB.
space.warn@@Mało miejsca: wolne {0} GB (minimum {1} GB).
space.continue@@Kontynuować mimo to? [t/N]: 
lock.busy@@Pobieranie do {0} już trwa w innym procesie.
config.loaded@@Konfiguracja wczytana. Dysk: {0}
bg.prompt@@Uruchomić pobieranie w tle (tmux)? [t/N]: 
doctor.title@@=== DOCTOR: SPRAWDZANIE ZALEŻNOŚCI ===
doctor.missing@@BRAK
doctor.required@@wymagane ->
doctor.optional@@opcjonalne ->
doctor.target@@Katalog docelowy: {0}
doctor.free@@Wolne miejsce: {0} z {1}
doctor.nodir@@Katalog docelowy {0} jeszcze nie istnieje.
doctor.ok@@Wszystkie wymagane narzędzia są dostępne.
doctor.install@@Zainstaluj brakujące narzędzia wymagane powyżej.
doctor.gog_login@@zalogowano: {0}
doctor.gog_noauth@@Brak logowania GOG (zaloguj się w Heroic lub przez gogdl auth)
bg.no_tmux@@Brak narzędzia tmux! Zainstaluj: sudo apt install tmux
bg.started@@Uruchomiono w tle w sesji tmux: {0}
bg.preview@@Podgląd na żywo: {0} (odłączenie: Ctrl+B, potem D)
bg.hint@@Log: {0}  |  Status: {1}
bg.finished@@ZAKOŃCZONO. Naciśnij Enter, aby zamknąć sesję...
logs.none@@Brak logów w {0}
logs.title@@=== LOGI POBRAŃ ({0}) ===
logs.col_file@@PLIK
logs.col_size@@ROZMIAR
logs.col_date@@DATA
logs.hint@@Podgląd: {0}
log.notfound@@Nie znaleziono logu dla: {0}
log.title@@=== LOG: {0} ===
log.live@@Sesja aktywna - podgląd na żywo (Ctrl+C aby wyjść).
sess.no_tmux@@Brak tmux - brak zadań w tle.
sess.none@@Brak aktywnych zadań pobierania.
sess.stopped@@Zatrzymano: {0}
sess.nosession@@Nie ma aktywnej sesji: {0}
sess.name@@Podaj nazwę sesji (zobacz: %N% status).
archive.id@@Podaj identyfikator elementu z Archive.org!
archive.fetch@@Pobieram metadane z Archive.org dla: {0}...
archive.none@@Nie znaleziono pasujących plików dla '{0}'.
archive.found@@Znaleziono plików: {0} (~{1}). Pobieram do: {2}
gog.notool@@Brak narzędzia gogdl!
gog.noauth@@Brak logowania GOG.
gog.install@@Pobieram gogdl z GitHuba...
gog.install_fail@@Nie udało się pobrać gogdl. Sprawdź połączenie z internetem.
gog.auth_ask@@Brak logowania GOG. Zalogować się teraz w terminalu? [t/N]: 
gog.auth_intro@@Otwórz w przeglądarce poniższy adres, zaloguj się i wklej kod z adresu po przekierowaniu (parametr code=...):
gog.auth_prompt@@Kod lub cały adres z code=...: 
gog.auth_wait@@Loguję do GOG...
gog.auth_ok@@Zalogowano do GOG. Plik logowania: {0}
gog.auth_fail@@Logowanie nie powiodło się (nieprawidłowy lub wygasły kod).
gog.auth_empty@@Nie podano kodu logowania.
dep.ask@@Brak narzędzia {0}. Doinstalować teraz? [t/N]: 
dep.installing@@Instaluję: {0}...
dep.failed@@Nie udało się zainstalować: {0}
dep.noroot@@Brak sudo/pkexec — nie mogę doinstalować automatycznie.
dep.nopm@@Nie rozpoznano menedżera pakietów — zainstaluj ręcznie: {0}
dep.nopkg@@Nie znam automatycznej instalacji dla: {0} — zainstaluj ręcznie.
dep.skipped@@Pominięto instalację: {0} — funkcja niedostępna.
dep.installed@@Zainstalowano: {0}
gog.query@@Wpisz fragment tytułu gry GOG (lub Enter dla pełnej listy): 
gog.os@@System [windows / linux] (Enter = windows): 
gog.lang@@Język [pl / en] (Enter = pl): 
gog.id@@Podaj GOG ID gry!
gog.files@@GOG: Pobieram pliki gry ({0} | {1} | {2}) -> {3}
steam.notool@@Brak narzędzia steamcmd!
steam.query@@Wpisz fragment tytułu gry Steam (lub Enter dla zapisanych w cache): 
steam.id@@Podaj Steam AppID!
steam.login@@Podaj login Steam (Enter = anuluj): 
steam.loginreq@@Wymagany login konta Steam!
steam.remember@@Zapamiętać login w konfiguracji? [t/N]: 
steam.dl@@SteamCMD: Pobieram AppID {0} -> {1}
epic.notool@@Brak narzędzia legendary!
epic.fetch@@Pobieram listę gier z Twojego konta Epic Games...
epic.query@@Wpisz fragment tytułu gry Epic (lub Enter dla pełnej listy): 
epic.id@@Podaj AppName gry z Epic Games!
epic.dl@@Epic (legendary): Pobieram {0} -> {1}
amazon.notool@@Brak narzędzia nile!
amazon.sync@@Synchronizuję bibliotekę Amazon Games...
amazon.query@@Wpisz fragment tytułu gry Amazon (lub Enter dla pełnej listy): 
amazon.id@@Podaj GameID gry z Amazon Games!
amazon.dl@@Amazon Games (nile): Pobieram {0} -> {1}
aria.id@@Podaj URL, link magnet lub ścieżkę do pliku .torrent / listy!
aria.batch@@aria2c: Pobieram wsadowo z listy {0} -> {1}
aria.single@@aria2c: Pobieram {0} -> {1}
media.url@@Podaj link do filmu/playlisty!
media.mp3@@yt-dlp: Pobieram MP3 -> {0}
media.video@@yt-dlp: Pobieram wideo -> {0}
notify.ok@@Zakończone
notify.fail@@Nieudane
notify.code@@kod {0}
status.title@@=== STATUS UDM (dysk: {0}) ===
status.nodir@@Katalog {0} jeszcze nie istnieje.
status.notmux@@Brak zainstalowanego tmux — brak podglądu zadań w tle.
status.install@@Zainstaluj: {0}
status.hint@@Podgląd logu: {0}   |   Zatrzymanie: {1}
help.title@@UDM — szybkie komendy:
help.menu@@Uruchamia interaktywne menu
help.archive@@Pobiera pliki z Archive.org
help.gog@@Szuka lub pobiera grę z GOG
help.steam@@Szuka lub pobiera grę ze Steam
help.epic@@Szuka lub pobiera grę z Epic Games
help.amazon@@Szuka lub pobiera grę z Amazon Games
help.aria@@Pobiera przez aria2c
help.yt@@Pobiera wideo lub MP3 (yt-dlp)
help.disk@@Zmienia domyślny dysk / katalog zapisu
help.status@@Pokazuje status zadań w tle i wolne miejsce
help.logs@@Lista logów pobrań
help.log@@Podgląd logu (na żywo, gdy sesja trwa)
help.stop@@Zatrzymuje zadania w tle
help.attach@@Podłącza do sesji tmux
help.doctor@@Sprawdza wymagane narzędzia i miejsce
help.config@@Edytuje plik konfiguracji ({0})
help.lang@@Przełącza język interfejsu (pl/en)
help.keys@@Klucze konfiguracji: {0}
cli.unknown@@Nieznana komenda: {0}
cli.hint@@Wpisz '%N% --help', aby zobaczyć listę dostępnych komend.
cli.bgusage@@Podaj komendę do uruchomienia w tle, np.: %N% --bg gog 1234567890
menu.tagline@@uniwersalny menedżer pobierania • gry • multimedia • linki
menu.brand@@Pobieraj co tylko chcesz, gdzie tylko chcesz - byle na linuxie:D
menu.title@@=== UNIWERSALNY MENEDŻER POBIERANIA (dysk: {0}) ===
menu.1@@Archive.org
menu.1d@@(-> gry-archive)
menu.2@@GOG.com
menu.2d@@(-> gry-gog + wyszukiwarka + pliki gry)
menu.3@@Steam
menu.3d@@(-> gry-steam + wyszukiwarka po nazwie)
menu.4@@Epic Games
menu.4d@@(-> gry-epic + lista z konta)
menu.5@@Link / Torrent
menu.5d@@(-> pobrane-linki przez aria2c)
menu.6@@Wideo / CDA / YT
menu.6d@@(-> media-yt/wideo)
menu.7@@Audio MP3 z YT
menu.7d@@(-> media-yt/mp3)
menu.8@@Status / Kolejka
menu.8d@@(aktywne zadania w tle + miejsce na dysku)
menu.9@@Amazon Games
menu.9d@@(-> gry-amazon + lista z konta)
menu.d@@Zmień dysk zapisu
menu.dd@@(aktualnie: {0})
menu.l@@Logi pobrań
menu.ld@@(historia logów z zadań w tle)
menu.s@@Zatrzymaj zadania
menu.sd@@(wszystkie sesje tmux w tle)
menu.k@@Doctor
menu.kd@@(sprawdzenie narzędzi i miejsca)
menu.c@@Konfiguracja
menu.cd@@(edycja {0})
menu.j@@Język / Language
menu.jd@@(aktualnie: {0})
menu.h@@Pomoc
menu.hd@@(ściągawka komend terminalowych)
menu.0@@Wyjście
menu.prompt@@Twój wybór [0-9, d, l, s, k, c, j, h]: 
menu.invalid@@Nieprawidłowy wybór.
menu.bye@@Do zobaczenia!
menu.archive_id@@Podaj identyfikator z Archive.org: 
menu.archive_filter@@Opcjonalny filtr nazwy pliku (Enter = wszystkie): 
menu.link@@Podaj URL, magnet lub ścieżkę do pliku z listą linków: 
menu.video@@Podaj link wideo (YouTube, CDA, itp.): 
menu.mp3@@Podaj link do pobrania jako MP3: 
menu.logsel@@Podaj nazwę sesji/logu do podglądu (Enter = powrót): 
lang.title@@=== JĘZYK / LANGUAGE ===
lang.current@@Aktualny język: {0}
lang.prompt@@Wybierz język [pl/en] (Enter = bez zmian): 
lang.set@@Język ustawiony na: {0}
lang.invalid@@Nieznany język: {0} (dozwolone: pl, en)
SLOWNIK_PL
}

slownik_en() {
    cat << 'SLOWNIK_EN'
msg.error@@ERROR
msg.warning@@WARNING
disk.title@@=== SELECT TARGET DISK / DIRECTORY ===
disk.badpath@@Permission denied or invalid path: {0}
disk.saved@@New root directory saved: {0}
check.disk@@Target directory {0} is unavailable or not writable!
space.low@@Not enough space: need ~{0} GB, free {1} GB.
space.warn@@Low disk space: {0} GB free (minimum {1} GB).
space.continue@@Continue anyway? [y/N]: 
lock.busy@@A download to {0} is already running in another process.
config.loaded@@Configuration loaded. Disk: {0}
bg.prompt@@Download in the background (tmux)? [y/N]: 
doctor.title@@=== DOCTOR: DEPENDENCY CHECK ===
doctor.missing@@MISSING
doctor.required@@required ->
doctor.optional@@optional ->
doctor.target@@Target directory: {0}
doctor.free@@Free space: {0} of {1}
doctor.nodir@@Target directory {0} does not exist yet.
doctor.ok@@All required tools are available.
doctor.install@@Install the missing required tools listed above.
doctor.gog_login@@logged in: {0}
doctor.gog_noauth@@No GOG login (sign in through Heroic or gogdl auth)
bg.no_tmux@@tmux is missing! Install it: sudo apt install tmux
bg.started@@Started in the background in tmux session: {0}
bg.preview@@Live preview: {0} (detach: Ctrl+B, then D)
bg.hint@@Log: {0}  |  Status: {1}
bg.finished@@FINISHED. Press Enter to close the session...
logs.none@@No logs in {0}
logs.title@@=== DOWNLOAD LOGS ({0}) ===
logs.col_file@@FILE
logs.col_size@@SIZE
logs.col_date@@DATE
logs.hint@@Preview: {0}
log.notfound@@No log found for: {0}
log.title@@=== LOG: {0} ===
log.live@@Session active - live preview (Ctrl+C to exit).
sess.no_tmux@@No tmux - no background tasks.
sess.none@@No active download tasks.
sess.stopped@@Stopped: {0}
sess.nosession@@No active session: {0}
sess.name@@Provide a session name (see: %N% status).
archive.id@@Provide an Archive.org item identifier!
archive.fetch@@Fetching Archive.org metadata for: {0}...
archive.none@@No matching files found for '{0}'.
archive.found@@Files found: {0} (~{1}). Downloading to: {2}
gog.notool@@gogdl is missing!
gog.noauth@@No GOG login found.
gog.install@@Downloading gogdl from GitHub...
gog.install_fail@@Could not download gogdl. Check your internet connection.
gog.auth_ask@@No GOG login found. Sign in now in the terminal? [y/N]: 
gog.auth_intro@@Open the address below in a browser, sign in, then paste the code from the redirect URL (the code=... parameter):
gog.auth_prompt@@Code or full URL containing code=...: 
gog.auth_wait@@Signing in to GOG...
gog.auth_ok@@Logged in to GOG. Login file: {0}
gog.auth_fail@@Login failed (invalid or expired code).
gog.auth_empty@@No login code provided.
dep.ask@@{0} is missing. Install it now? [y/N]: 
dep.installing@@Installing: {0}...
dep.failed@@Failed to install: {0}
dep.noroot@@No sudo/pkexec — cannot install automatically.
dep.nopm@@No supported package manager found — install manually: {0}
dep.nopkg@@No automatic install known for: {0} — install it manually.
dep.skipped@@Installation skipped: {0} — feature unavailable.
dep.installed@@Installed: {0}
gog.query@@Type part of the GOG game title (or Enter for the full list): 
gog.os@@OS [windows / linux] (Enter = windows): 
gog.lang@@Language [pl / en] (Enter = pl): 
gog.id@@Provide the GOG game ID!
gog.files@@GOG: downloading game files ({0} | {1} | {2}) -> {3}
steam.notool@@steamcmd is missing!
steam.query@@Type part of the Steam game title (or Enter for cached entries): 
steam.id@@Provide the Steam AppID!
steam.login@@Steam login (Enter = cancel): 
steam.loginreq@@A Steam account login is required!
steam.remember@@Remember the login in the config? [y/N]: 
steam.dl@@SteamCMD: downloading AppID {0} -> {1}
epic.notool@@legendary is missing!
epic.fetch@@Fetching the game list from your Epic Games account...
epic.query@@Type part of the Epic game title (or Enter for the full list): 
epic.id@@Provide the Epic Games AppName!
epic.dl@@Epic (legendary): downloading {0} -> {1}
amazon.notool@@nile is missing!
amazon.sync@@Syncing the Amazon Games library...
amazon.query@@Type part of the Amazon game title (or Enter for the full list): 
amazon.id@@Provide the Amazon Games GameID!
amazon.dl@@Amazon Games (nile): downloading {0} -> {1}
aria.id@@Provide a URL, magnet link or a .torrent / list file path!
aria.batch@@aria2c: batch download from list {0} -> {1}
aria.single@@aria2c: downloading {0} -> {1}
media.url@@Provide a video/playlist link!
media.mp3@@yt-dlp: downloading MP3 -> {0}
media.video@@yt-dlp: downloading video -> {0}
notify.ok@@Finished
notify.fail@@Failed
notify.code@@code {0}
status.title@@=== UDM STATUS (disk: {0}) ===
status.nodir@@Directory {0} does not exist yet.
status.notmux@@tmux is not installed - no background task preview.
status.install@@Install: {0}
status.hint@@View log: {0}   |   Stop: {1}
help.title@@UDM — quick commands:
help.menu@@Start the interactive menu
help.archive@@Download files from Archive.org
help.gog@@Search or download a GOG game
help.steam@@Search or download a Steam game
help.epic@@Search or download an Epic Games game
help.amazon@@Search or download an Amazon Games game
help.aria@@Download via aria2c
help.yt@@Download video or MP3 (yt-dlp)
help.disk@@Change the default disk / save directory
help.status@@Show background tasks and free space
help.logs@@List of download logs
help.log@@View a log (live while the session runs)
help.stop@@Stop background tasks
help.attach@@Attach to a tmux session
help.doctor@@Check required tools and free space
help.config@@Edit the configuration file ({0})
help.lang@@Switch the interface language (pl/en)
help.keys@@Config keys: {0}
cli.unknown@@Unknown command: {0}
cli.hint@@Type '%N% --help' to list available commands.
cli.bgusage@@Provide a command to run in the background, e.g.: %N% --bg gog 1234567890
menu.tagline@@universal download manager • games • media • links
menu.brand@@Download whatever you want, wherever you want - as long as it's on Linux :D
menu.title@@=== UNIVERSAL DOWNLOAD MANAGER (disk: {0}) ===
menu.1@@Archive.org
menu.1d@@(-> games-archive)
menu.2@@GOG.com
menu.2d@@(-> games-gog + search + game files)
menu.3@@Steam
menu.3d@@(-> games-steam + search by title)
menu.4@@Epic Games
menu.4d@@(-> games-epic + account list)
menu.5@@Link / Torrent
menu.5d@@(-> downloaded-links via aria2c)
menu.6@@Video / CDA / YT
menu.6d@@(-> media-yt/video)
menu.7@@MP3 audio from YT
menu.7d@@(-> media-yt/mp3)
menu.8@@Status / Queue
menu.8d@@(active background tasks + disk space)
menu.9@@Amazon Games
menu.9d@@(-> games-amazon + account list)
menu.d@@Change save disk
menu.dd@@(current: {0})
menu.l@@Download logs
menu.ld@@(log history from background tasks)
menu.s@@Stop tasks
menu.sd@@(all background tmux sessions)
menu.k@@Doctor
menu.kd@@(check tools and free space)
menu.c@@Configuration
menu.cd@@(edit {0})
menu.j@@Language / Język
menu.jd@@(current: {0})
menu.h@@Help
menu.hd@@(terminal command cheat sheet)
menu.0@@Exit
menu.prompt@@Your choice [0-9, d, l, s, k, c, j, h]: 
menu.invalid@@Invalid choice.
menu.bye@@See you!
menu.archive_id@@Archive.org item identifier: 
menu.archive_filter@@Optional file name filter (Enter = all): 
menu.link@@URL, magnet or path to a links file: 
menu.video@@Video link (YouTube, CDA, etc.): 
menu.mp3@@Link to download as MP3: 
menu.logsel@@Session/log name to preview (Enter = back): 
lang.title@@=== JĘZYK / LANGUAGE ===
lang.current@@Current language: {0}
lang.prompt@@Choose language [pl/en] (Enter = unchanged): 
lang.set@@Language set to: {0}
lang.invalid@@Unknown language: {0} (allowed: pl, en)
SLOWNIK_EN
}

declare -A TEKST

# Wczytuje słownik wybranego języka do tablicy TEKST.
zaladuj_jezyk() {
    TEKST=()
    local zrodlo linia klucz tekst
    case "$JEZYK" in
        en) zrodlo=$(slownik_en) ;;
        *) zrodlo=$(slownik_pl) ;;
    esac
    while IFS= read -r linia; do
        [ -z "$linia" ] && continue
        klucz="${linia%%@@*}"
        tekst="${linia#*@@}"
        TEKST["$klucz"]="$tekst"
    done <<< "$zrodlo"
    export POB_LANG="$JEZYK"
}

# t <klucz> [arg0] [arg1] ... — zwraca przetłumaczony tekst z podstawionymi {0}, {1}, ...
t() {
    local klucz="$1"
    shift || true
    local tekst="${TEKST[$klucz]:-$klucz}"
    local idx=0 arg
    for arg in "$@"; do
        tekst="${tekst//\{$idx\}/$arg}"
        idx=$((idx + 1))
    done
    tekst="${tekst//%N%/$NAZWA}"
    printf '%s' "$tekst"
}

# Zmienia język interfejsu i zapisuje go w konfiguracji.
ustaw_jezyk() {
    local nowy="$1"
    if [ -z "$nowy" ]; then
        echo -e "${CYAN}$(t lang.title)${NC}"
        echo -e "$(t lang.current "$JEZYK")"
        read -rp "$(t lang.prompt)" nowy
        [ -z "$nowy" ] && return 0
    fi
    nowy="${nowy,,}"
    case "$nowy" in
        pl|pl-pl|polski|polish) nowy="pl" ;;
        en|en-us|en-gb|english|angielski) nowy="en" ;;
        *)
            echo -e "${RED}$(t lang.invalid "$nowy")${NC}"
            return 1
            ;;
    esac
    JEZYK="$nowy"
    zapisz_klucz JEZYK "$nowy"
    zaladuj_jezyk
    echo -e "${GREEN}$(t lang.set "$nowy")${NC}"
}

zaladuj_jezyk

# Zapisuje/aktualizuje pojedynczy klucz w config.env, zachowując pozostałe.
zapisz_klucz() {
    local klucz="$1"
    local wartosc="$2"
    mkdir -p "$CONFIG_DIR"
    touch "$CONFIG_FILE"
    python3 - "$CONFIG_FILE" "$klucz" "$wartosc" << 'CFG_PY'
import sys, shlex, os

path, key, value = sys.argv[1], sys.argv[2], sys.argv[3]
lines, found = [], False

if os.path.exists(path):
    with open(path, "r", encoding="utf-8") as f:
        for line in f.read().splitlines():
            stripped = line.lstrip()
            if not stripped.startswith("#") and line.split("=", 1)[0].strip() == key:
                lines.append(f"{key}={shlex.quote(value)}")
                found = True
            else:
                lines.append(line)

if not found:
    lines.append(f"{key}={shlex.quote(value)}")

tmp = path + ".tmp"
with open(tmp, "w", encoding="utf-8") as f:
    f.write("\n".join(lines).rstrip() + "\n")
os.replace(tmp, path)
CFG_PY
}

ustaw_sciezki_katalogow() {
    DIR_ARCHIVE="$MOUNT_POINT/gry-archive"
    DIR_GOG="$MOUNT_POINT/gry-gog"
    DIR_STEAM="$MOUNT_POINT/gry-steam"
    DIR_EPIC="$MOUNT_POINT/gry-epic"
    DIR_AMAZON="$MOUNT_POINT/gry-amazon"
    DIR_ARIA="$MOUNT_POINT/pobrane-linki"
    DIR_MEDIA="$MOUNT_POINT/media-yt"
    DIR_LOGS="$MOUNT_POINT/logi"
}

wybierz_dysk_docelowy() {
    echo -e "${CYAN}$(t disk.title)${NC}"
    local SELECTED_PATH
    SELECTED_PATH=$(python3 - "${MOUNT_POINT:-}" << 'DISK_PY'
import sys, os, shutil

EN = os.environ.get("POB_LANG") == "en"
def T(pl, en):
    return en if EN else pl

current_mp = sys.argv[1]
candidates = []

def add_cand(path, label):
    if not path:
        return
    norm = os.path.normpath(path)
    if any(c["path"] == norm for c in candidates):
        return
    try:
        if os.path.basename(norm).lower() in ("cdrom", "cdrom0", "floppy"):
            return
        if norm == os.path.expanduser("~/Pobieracz"):
            os.makedirs(norm, exist_ok=True)
        target_stat = norm if os.path.exists(norm) else os.path.dirname(norm)
        if os.path.exists(target_stat) and os.access(target_stat, os.W_OK):
            total, used, free = shutil.disk_usage(target_stat)
            candidates.append({
                "path": norm,
                "label": label,
                "free": T(f"{free / (1024**3):.1f} GB wolne / {total / (1024**3):.1f} GB", f"{free / (1024**3):.1f} GB free / {total / (1024**3):.1f} GB")
            })
    except Exception:
        pass

if current_mp:
    add_cand(current_mp, T("Aktualnie ustawiony katalog", "Currently selected directory"))
if os.path.exists("/mnt/dysk_usb"):
    add_cand("/mnt/dysk_usb", T("Dedykowany dysk USB (/mnt/dysk_usb)", "Dedicated USB drive (/mnt/dysk_usb)"))

for base in ("/mnt", "/media", f"/media/{os.environ.get('USER', '')}"):
    if os.path.isdir(base):
        try:
            for entry in sorted(os.listdir(base)):
                full = os.path.join(base, entry)
                if os.path.ismount(full) or os.path.isdir(full):
                    add_cand(full, T(f"Zamontowany wolumen ({full})", f"Mounted volume ({full})"))
        except Exception:
            pass

add_cand(os.path.expanduser("~/Pobieracz"), T("Katalog domowy (~/Pobieracz)", "Home directory (~/Pobieracz)"))

print("", file=sys.stderr)
print(f"{'NR':<4} | {T('ŚCIEŻKA ZAPISU', 'SAVE PATH'):<32} | {T('OPIS / MIEJSCE NA DYSKU', 'DESCRIPTION / FREE SPACE')}", file=sys.stderr)
print("-" * 82, file=sys.stderr)
for idx, c in enumerate(candidates, 1):
    print(f"{idx:<4} | {c['path']:<32} | {c['label']} [{c['free']}]", file=sys.stderr)

print("", file=sys.stderr)
sys.stderr.write(T("Wybierz NUMER z listy lub wpisz własną ścieżkę (Enter = anuluj): ", "Enter a NUMBER or type a custom path (Enter = cancel): "))
sys.stderr.flush()
with open("/dev/tty", "r", encoding="utf-8") as tty:
    choice = tty.readline().strip()

if not choice:
    sys.exit(0)
if choice.isdigit() and 1 <= int(choice) <= len(candidates):
    print(candidates[int(choice) - 1]["path"])
else:
    print(os.path.expanduser(choice))
DISK_PY
)
    [ -z "$SELECTED_PATH" ] && return 0

    mkdir -p "$SELECTED_PATH" 2>/dev/null || {
        echo -e "${RED}[$(t msg.error)] $(t disk.badpath "$SELECTED_PATH")${NC}"
        return 1
    }

    MOUNT_POINT="$SELECTED_PATH"
    zapisz_klucz MOUNT_POINT "$MOUNT_POINT"
    ustaw_sciezki_katalogow
    echo -e "${GREEN}$(t disk.saved "$MOUNT_POINT")${NC}"
}

if [ -z "${MOUNT_POINT:-}" ]; then
    if [ -d "/mnt/dysk_usb" ] && [ -w "/mnt/dysk_usb" ]; then
        MOUNT_POINT="/mnt/dysk_usb"
        zapisz_klucz MOUNT_POINT "$MOUNT_POINT"
    elif [ -t 0 ]; then
        wybierz_dysk_docelowy
    fi
    [ -z "${MOUNT_POINT:-}" ] && MOUNT_POINT="$HOME/Pobieracz"
fi

ustaw_sciezki_katalogow

# --- POMOCNICZE ---
sprawdz_dysk() {
    if mkdir -p "$MOUNT_POINT" 2>/dev/null && [ -w "$MOUNT_POINT" ]; then
        return 0
    fi
    echo -e "${RED}[$(t msg.error)] $(t check.disk "$MOUNT_POINT")${NC}"
    wybierz_dysk_docelowy || exit 1
}

# Powiadomienie pulpitu (jeśli dostępne) - używane po zakończeniu zadań.
powiadom() {
    local tytul="$1"
    local tresc="$2"
    local stan="${3:-ok}"
    command -v notify-send >/dev/null 2>&1 || return 0
    local ikona="dialog-information"
    [ "$stan" == "blad" ] && ikona="dialog-error"
    notify-send -i "$ikona" -a "UDM" "$tytul" "$tresc" 2>/dev/null || true
}

wolne_mb() {
    df -Pm "$MOUNT_POINT" 2>/dev/null | awk 'NR==2 {print $4}'
}

# sprawdz_miejsce [wymagane_MB]
# Blokuje pobieranie, gdy zabraknie miejsca; ostrzega poniżej MIN_FREE_GB.
sprawdz_miejsce() {
    local wymagane_mb="${1:-0}"
    local wolne
    wolne=$(wolne_mb)
    [ -z "$wolne" ] && return 0

    if [ "$wymagane_mb" -gt 0 ] && [ "$wolne" -lt "$wymagane_mb" ]; then
        echo -e "${RED}[$(t msg.error)] $(t space.low "$((wymagane_mb / 1024))" "$((wolne / 1024))")${NC}"
        return 1
    fi

    if [ "$wolne" -lt $((MIN_FREE_GB * 1024)) ]; then
        echo -e "${YELLOW}[$(t msg.warning)] $(t space.warn "$((wolne / 1024))" "$MIN_FREE_GB")${NC}"
        if [ -t 0 ]; then
            local odp
            read -rp "$(t space.continue)" odp
            [[ "$odp" =~ ^[tTyY]$ ]] || return 1
        fi
    fi
    return 0
}

# Uruchamia komendę pod blokadą katalogu docelowego (jeden proces na cel).
z_lockiem() {
    local cel="$1"
    shift
    if ! command -v flock >/dev/null 2>&1; then
        "$@"
        return $?
    fi
    mkdir -p "$STATE_DIR"
    local klucz
    klucz=$(printf '%s' "$cel" | md5sum | cut -d' ' -f1)
    (
        exec 9>"$STATE_DIR/lock_$klucz" || exit 0
        if ! flock -n 9; then
            echo -e "${RED}[$(t msg.error)] $(t lock.busy "$cel")${NC}"
            exit 3
        fi
        "$@"
    )
}

edytuj_config() {
    mkdir -p "$CONFIG_DIR"
    touch "$CONFIG_FILE"
    "${EDITOR:-nano}" "$CONFIG_FILE" || return 1
    # shellcheck disable=SC1090
    source "$CONFIG_FILE"
    MIN_FREE_GB="${MIN_FREE_GB:-5}"
    DOMYSLNIE_BG="${DOMYSLNIE_BG:-n}"
    YT_QUALITY="${YT_QUALITY:-best}"
    ARIA_CONN="${ARIA_CONN:-16}"
    ustaw_sciezki_katalogow
    echo -e "${GREEN}$(t config.loaded "$MOUNT_POINT")${NC}"
}

# Pytanie o tryb tła z domyślną wartością z konfiguracji.
pytaj_o_tlo() {
    local odp
    read -rp "$(t bg.prompt)" odp
    odp="${odp:-$DOMYSLNIE_BG}"
    [[ "$odp" =~ ^[tTyY]$ ]]
}

pakiet_dla() {
    case "$1" in
        python3) echo python3 ;;
        tmux) echo tmux ;;
        aria2c) echo aria2 ;;
        ffmpeg) echo ffmpeg ;;
        yt-dlp) echo yt-dlp ;;
        notify-send) echo libnotify-bin ;;
        flock) echo util-linux ;;
        gogdl) echo "gogdl (pobierany automatycznie)" ;;
        steamcmd) echo "steamcmd (repo Valve)" ;;
        legendary) echo "pipx install legendary-gl" ;;
        nile) echo "pipx install nile" ;;
        *) echo "$1" ;;
    esac
}

# Znajduje binarkę gogdl: GOGDL_BIN z configu -> PATH -> Heroic (Flatpak/natywny).
znajdz_gogdl() {
    local kandydat
    if [ -n "${GOGDL_BIN:-}" ] && [ -x "$GOGDL_BIN" ]; then
        printf '%s\n' "$GOGDL_BIN"
        return 0
    fi
    if command -v gogdl >/dev/null 2>&1; then
        command -v gogdl
        return 0
    fi
    local wzgledny="files/bin/heroic/resources/app.asar.unpacked/build/bin/x64/linux/gogdl"
    if command -v flatpak >/dev/null 2>&1; then
        local heroic_loc
        heroic_loc=$(flatpak info --show-location com.heroicgameslauncher.hgl 2>/dev/null)
        if [ -n "$heroic_loc" ] && [ -x "$heroic_loc/$wzgledny" ]; then
            printf '%s\n' "$heroic_loc/$wzgledny"
            return 0
        fi
    fi
    local kandydaci=(
        "$HOME/.local/bin/gogdl"
        "$HOME/.local/share/flatpak/app/com.heroicgameslauncher.hgl/current/active/$wzgledny"
        "/var/lib/flatpak/app/com.heroicgameslauncher.hgl/current/active/$wzgledny"
        "/opt/Heroic/resources/app.asar.unpacked/build/bin/x64/linux/gogdl"
        "/usr/lib/heroic/resources/app.asar.unpacked/build/bin/x64/linux/gogdl"
    )
    for kandydat in "${kandydaci[@]}"; do
        if [ -x "$kandydat" ]; then
            printf '%s\n' "$kandydat"
            return 0
        fi
    done
    return 1
}

# Znajduje plik logowania GOG: GOG_AUTH_FILE z configu -> UDM -> Heroic (natywny/Flatpak).
znajdz_gog_auth() {
    local kandydat
    local kandydaci=(
        "${GOG_AUTH_FILE:-}"
        "$CONFIG_DIR/gog_auth.json"
        "${XDG_CONFIG_HOME:-$HOME/.config}/heroic/gog_store/auth.json"
        "$HOME/.var/app/com.heroicgameslauncher.hgl/config/heroic/gog_store/auth.json"
    )
    for kandydat in "${kandydaci[@]}"; do
        if [ -n "$kandydat" ] && [ -s "$kandydat" ]; then
            printf '%s\n' "$kandydat"
            return 0
        fi
    done
    return 1
}

# ==============================================================================
# AUTOMATYCZNA INSTALACJA BRAKUJĄCYCH NARZĘDZI
# ==============================================================================
GOG_AUTH_URL="https://auth.gog.com/auth?client_id=46899977096215655&redirect_uri=https%3A%2F%2Fembed.gog.com%2Fon_login_success%3Forigin%3Dclient&response_type=code&layout=galaxy"

pytaj_instalacje() {
    local nazwa="$1" odp
    [ -t 0 ] || return 1
    [ "${UDM_BG:-0}" == "1" ] && return 1
    read -rp "$(t dep.ask "$nazwa")" odp
    [[ "$odp" =~ ^[tTyY]$ ]]
}

jak_root() {
    if [ "$(id -u)" -eq 0 ]; then
        "$@"
    elif command -v sudo >/dev/null 2>&1; then
        sudo "$@"
    elif command -v pkexec >/dev/null 2>&1; then
        pkexec "$@"
    else
        echo -e "${RED}[$(t msg.error)] $(t dep.noroot)${NC}" >&2
        return 1
    fi
}

menadzer_pakietow() {
    local pm
    for pm in apt-get dnf pacman zypper apk; do
        if command -v "$pm" >/dev/null 2>&1; then
            printf '%s\n' "$pm"
            return 0
        fi
    done
    return 1
}

pakiety_systemowe() {
    local pm="$1" narzedzie="$2"
    case "$pm:$narzedzie" in
        *:aria2c) echo aria2 ;;
        *:ffmpeg) echo ffmpeg ;;
        *:tmux) echo tmux ;;
        *:flock) echo util-linux ;;
        *:curl) echo curl ;;
        *:python3) echo python3 ;;
        *:pipx)
            case "$pm" in
                apt-get) echo pipx ;;
                dnf) echo pipx ;;
                pacman) echo python-pipx ;;
                zypper) echo python3-pipx ;;
                apk) echo py3-pipx ;;
            esac
            ;;
        *:notify-send)
            case "$pm" in
                apt-get) echo libnotify-bin ;;
                zypper) echo libnotify-tools ;;
                *) echo libnotify ;;
            esac
            ;;
        apt-get:steamcmd|dnf:steamcmd) echo steamcmd ;;
        *) echo "" ;;
    esac
}

zainstaluj_systemowe() {
    local narzedzie="$1" pm pakiety
    if ! pm=$(menadzer_pakietow); then
        echo -e "${RED}[$(t msg.error)] $(t dep.nopm "$narzedzie")${NC}" >&2
        return 1
    fi
    pakiety=$(pakiety_systemowe "$pm" "$narzedzie")
    if [ -z "$pakiety" ]; then
        echo -e "${YELLOW}$(t dep.nopkg "$narzedzie")${NC}" >&2
        return 1
    fi
    echo -e "${CYAN}$(t dep.installing "$narzedzie")${NC}" >&2
    case "$pm" in
        apt-get)
            if [ "$narzedzie" == "steamcmd" ] && ! apt-cache show steamcmd >/dev/null 2>&1; then
                if command -v add-apt-repository >/dev/null 2>&1; then
                    jak_root add-apt-repository -y multiverse && jak_root apt-get update
                fi
            fi
            jak_root apt-get install -y $pakiety
            ;;
        dnf) jak_root dnf install -y $pakiety ;;
        pacman) jak_root pacman -Sy --needed --noconfirm $pakiety ;;
        zypper) jak_root zypper --non-interactive install $pakiety ;;
        apk) jak_root apk add $pakiety ;;
        *) return 1 ;;
    esac
}

zainstaluj_pipx() {
    local pakiet="$1" binarka="$2"
    command -v "$binarka" >/dev/null 2>&1 && return 0
    if ! command -v pipx >/dev/null 2>&1; then
        zainstaluj_systemowe pipx || return 1
    fi
    command -v pipx >/dev/null 2>&1 || return 1
    echo -e "${CYAN}$(t dep.installing "$binarka")${NC}" >&2
    pipx install "$pakiet" || return 1
    export PATH="$HOME/.local/bin:$PATH"
    command -v "$binarka" >/dev/null 2>&1
}

zainstaluj_gogdl() {
    local arch url dest
    case "$(uname -m)" in
        x86_64|amd64) arch="x86_64" ;;
        aarch64|arm64) arch="arm64" ;;
        *)
            echo -e "${YELLOW}$(t dep.nopkg "gogdl (arch $(uname -m))")${NC}" >&2
            return 1
            ;;
    esac
    dest="$HOME/.local/bin/gogdl"
    mkdir -p "$HOME/.local/bin" || return 1
    url="https://github.com/Heroic-Games-Launcher/heroic-gogdl/releases/latest/download/gogdl_linux_${arch}"
    echo -e "${CYAN}$(t gog.install)${NC}" >&2
    if command -v curl >/dev/null 2>&1; then
        curl -fL --retry 2 -o "$dest.tmp" "$url" >&2 || { rm -f "$dest.tmp"; return 1; }
    elif command -v wget >/dev/null 2>&1; then
        wget -O "$dest.tmp" "$url" >&2 || { rm -f "$dest.tmp"; return 1; }
    else
        zainstaluj_systemowe curl || return 1
        curl -fL --retry 2 -o "$dest.tmp" "$url" >&2 || { rm -f "$dest.tmp"; return 1; }
    fi
    chmod +x "$dest.tmp" && mv -f "$dest.tmp" "$dest" || { rm -f "$dest.tmp"; return 1; }
    export PATH="$HOME/.local/bin:$PATH"
    echo -e "${GREEN}$(t dep.installed "$dest")${NC}" >&2
}

zainstaluj_narzedzie() {
    local narzedzie="$1"
    case "$narzedzie" in
        gogdl) zainstaluj_gogdl ;;
        yt-dlp) zainstaluj_pipx yt-dlp yt-dlp ;;
        legendary) zainstaluj_pipx legendary-gl legendary ;;
        nile) zainstaluj_pipx nile nile ;;
        steamcmd|aria2c|tmux|ffmpeg|flock|notify-send|curl|python3|pipx)
            zainstaluj_systemowe "$narzedzie" ;;
        *) return 1 ;;
    esac
}

zapewnij_narzedzie() {
    local narzedzie="$1"
    command -v "$narzedzie" >/dev/null 2>&1 && return 0
    if ! pytaj_instalacje "$narzedzie"; then
        echo -e "${YELLOW}$(t dep.skipped "$narzedzie")${NC}" >&2
        return 1
    fi
    zainstaluj_narzedzie "$narzedzie" || {
        echo -e "${RED}[$(t msg.error)] $(t dep.failed "$narzedzie")${NC}" >&2
        return 1
    }
    command -v "$narzedzie" >/dev/null 2>&1
}

zapewnij_gogdl() {
    local sciezka
    if sciezka=$(znajdz_gogdl); then
        printf '%s\n' "$sciezka"
        return 0
    fi
    if ! pytaj_instalacje "gogdl"; then
        echo -e "${YELLOW}$(t dep.skipped "gogdl")${NC}" >&2
        return 1
    fi
    zainstaluj_gogdl || {
        echo -e "${RED}[$(t msg.error)] $(t gog.install_fail)${NC}" >&2
        return 1
    }
    znajdz_gogdl
}

zaloguj_gog() {
    local gogdl sciezka kod wynik
    if ! gogdl=$(znajdz_gogdl); then
        echo -e "${RED}[$(t msg.error)] $(t gog.notool)${NC}" >&2
        return 1
    fi
    mkdir -p "$CONFIG_DIR"
    sciezka="$CONFIG_DIR/gog_auth.json"
    echo -e "${CYAN}$(t gog.auth_intro)${NC}" >&2
    echo -e "${BOLD}$GOG_AUTH_URL${NC}" >&2
    read -rp "$(t gog.auth_prompt)" kod
    kod=$(python3 - "$kod" << 'GOG_AUTH_PY'
import sys, urllib.parse
value = sys.argv[1].strip()
if "code=" in value:
    value = value.split("code=", 1)[1].split("&", 1)[0]
print(urllib.parse.unquote(value))
GOG_AUTH_PY
)
    if [ -z "$kod" ]; then
        echo -e "${RED}[$(t msg.error)] $(t gog.auth_empty)${NC}" >&2
        return 1
    fi
    echo -e "${CYAN}$(t gog.auth_wait)${NC}" >&2
    wynik=$("$gogdl" --auth-config-path "$sciezka" auth --code "$kod" 2>&1)
    if printf '%s' "$wynik" | grep -q '"access_token"'; then
        echo -e "${GREEN}$(t gog.auth_ok "$sciezka")${NC}" >&2
        return 0
    fi
    echo -e "${RED}[$(t msg.error)] $(t gog.auth_fail)${NC}" >&2
    return 1
}

zapewnij_gog_auth() {
    local sciezka
    if sciezka=$(znajdz_gog_auth); then
        printf '%s\n' "$sciezka"
        return 0
    fi
    echo -e "${YELLOW}$(t gog.noauth)${NC}" >&2
    [ -t 0 ] || return 1
    [ "${UDM_BG:-0}" == "1" ] && return 1
    local odp
    read -rp "$(t gog.auth_ask)" odp
    [[ "$odp" =~ ^[tTyY]$ ]] || return 1
    zaloguj_gog || return 1
    znajdz_gog_auth
}

zapewnij_dla_zadania() {
    case "$1" in
        archive|aria|link) zapewnij_narzedzie aria2c ;;
        gog) zapewnij_gogdl >/dev/null && zapewnij_gog_auth >/dev/null ;;
        steam) zapewnij_narzedzie steamcmd ;;
        epic) zapewnij_narzedzie legendary ;;
        amazon|prime) zapewnij_narzedzie nile ;;
        yt|cda|media) zapewnij_narzedzie yt-dlp && zapewnij_narzedzie ffmpeg ;;
        *) return 0 ;;
    esac
}

sprawdz_zaleznosci() {
    echo -e "${CYAN}$(t doctor.title)${NC}"
    echo ""
    local narzedzie pakiet brak=0 gogdl_sciezka="" gog_auth_sciezka=""
    local -a brakujace=()
    for narzedzie in python3 tmux aria2c yt-dlp ffmpeg gogdl steamcmd legendary nile notify-send flock; do
        if [ "$narzedzie" == "gogdl" ]; then
            if gogdl_sciezka=$(znajdz_gogdl); then
                printf "  ${GREEN}[OK]${NC}   %-12s %s\n" "gogdl" "$gogdl_sciezka"
            else
                printf "  ${YELLOW}[--]${NC}   %-12s %s %s\n" "gogdl" "$(t doctor.optional)" "$(pakiet_dla gogdl)"
                brakujace+=("gogdl")
            fi
            continue
        fi
        pakiet=$(pakiet_dla "$narzedzie")
        if command -v "$narzedzie" >/dev/null 2>&1; then
            printf "  ${GREEN}[OK]${NC}   %-12s %s\n" "$narzedzie" "$(command -v "$narzedzie")"
        else
            case "$narzedzie" in
                python3|tmux|aria2c)
                    printf "  ${RED}[%s]${NC} %-12s %s %s\n" "$(t doctor.missing)" "$narzedzie" "$(t doctor.required)" "$pakiet"
                    brak=1
                    ;;
                *)
                    printf "  ${YELLOW}[--]${NC}   %-12s %s %s\n" "$narzedzie" "$(t doctor.optional)" "$pakiet"
                    ;;
            esac
            brakujace+=("$narzedzie")
        fi
    done
    if [ -n "$gogdl_sciezka" ]; then
        if gog_auth_sciezka=$(znajdz_gog_auth); then
            printf "  ${GREEN}[OK]${NC}   %-12s %s\n" "GOG login" "$(t doctor.gog_login "$gog_auth_sciezka")"
        else
            printf "  ${YELLOW}[--]${NC}   %-12s %s\n" "GOG login" "$(t doctor.gog_noauth)"
        fi
    fi
    echo ""
    if [ -d "$MOUNT_POINT" ]; then
        echo -e "  $(t doctor.target "${BOLD}$MOUNT_POINT${NC}")"
        local df_razem df_wolne
        read -r df_razem df_wolne < <(df -h "$MOUNT_POINT" | awk 'NR==2 {print $2, $4}')
        echo -e "  $(t doctor.free "$df_wolne" "$df_razem")"
    else
        echo -e "  ${YELLOW}$(t doctor.nodir "$MOUNT_POINT")${NC}"
    fi
    echo ""
    if [ "$brak" -eq 0 ]; then
        echo -e "${GREEN}$(t doctor.ok)${NC}"
    else
        echo -e "${YELLOW}$(t doctor.install)${NC}"
    fi
    if [ "${#brakujace[@]}" -gt 0 ] && [ -t 0 ] && [ "${UDM_BG:-0}" != "1" ]; then
        echo ""
        local odp
        for narzedzie in "${brakujace[@]}"; do
            if pytaj_instalacje "$narzedzie"; then
                zainstaluj_narzedzie "$narzedzie" || \
                    echo -e "${RED}[$(t msg.error)] $(t dep.failed "$narzedzie")${NC}"
            fi
        done
        if znajdz_gogdl >/dev/null 2>&1 && ! znajdz_gog_auth >/dev/null 2>&1; then
            read -rp "$(t gog.auth_ask)" odp
            if [[ "$odp" =~ ^[tTyY]$ ]]; then
                zaloguj_gog || true
            fi
        fi
    fi
    return "$brak"
}

uruchom_w_tle() {
    if ! command -v tmux >/dev/null 2>&1; then
        if ! zapewnij_narzedzie tmux; then
            echo -e "${RED}[$(t msg.error)] $(t bg.no_tmux)${NC}"
            return 1
        fi
    fi
    zapewnij_dla_zadania "$1" || return 1
    sprawdz_dysk
    mkdir -p "$DIR_LOGS"
    local SESJA="dl_${1:-zadanie}_$(date +%H%M%S)_$$"
    local LOG="$DIR_LOGS/$SESJA.log"
    local CMD_STR LOG_CMD
    CMD_STR="UDM_BG=1 $(printf '%q ' "$SELF" "$@")"
    LOG_CMD=$(printf 'cat >> %q' "$LOG")
    tmux new-session -d -s "$SESJA" "$CMD_STR; echo ''; echo '$(t bg.finished)'; read -r _"
    tmux pipe-pane -o -t "$SESJA" "$LOG_CMD" 2>/dev/null || true
    echo -e "${GREEN}$(t bg.started "${BOLD}$SESJA${NC}")"
    echo -e "$(t bg.preview "${CYAN}tmux attach -t $SESJA${NC}")"
    echo -e "$(t bg.hint "${CYAN}$NAZWA log $SESJA${NC}" "${CYAN}$NAZWA status${NC}")"
}

# ==============================================================================
# LOGI I STEROWANIE ZADANIAMI W TLE
# ==============================================================================
pokaz_logi() {
    mkdir -p "$DIR_LOGS"
    local pliki
    pliki=$(ls -1t "$DIR_LOGS"/*.log 2>/dev/null || true)
    if [ -z "$pliki" ]; then
        echo -e "${YELLOW}$(t logs.none "$DIR_LOGS")${NC}"
        return 0
    fi
    echo -e "${CYAN}$(t logs.title "$DIR_LOGS")${NC}"
    printf "%-46s %10s  %s\n" "$(t logs.col_file)" "$(t logs.col_size)" "$(t logs.col_date)"
    local f
    while IFS= read -r f; do
        printf "%-46s %10s  %s\n" "$(basename "$f")" "$(du -h "$f" | cut -f1)" "$(date -r "$f" '+%Y-%m-%d %H:%M')"
    done <<< "$pliki"
    echo ""
    echo -e "$(t logs.hint "${CYAN}$NAZWA log <nazwa_sesji>${NC}")"
}

pokaz_log() {
    local arg="$1"
    mkdir -p "$DIR_LOGS"
    if [ -z "$arg" ]; then
        pokaz_logi
        return 0
    fi
    local plik=""
    if [ -f "$arg" ]; then
        plik="$arg"
    elif [ -f "$DIR_LOGS/$arg.log" ]; then
        plik="$DIR_LOGS/$arg.log"
    elif [ -f "$DIR_LOGS/$arg" ]; then
        plik="$DIR_LOGS/$arg"
    else
        echo -e "${RED}$(t log.notfound "$arg")${NC}"
        pokaz_logi
        return 1
    fi
    echo -e "${CYAN}$(t log.title "$plik")${NC}"
    if command -v tmux >/dev/null 2>&1 && tmux has-session -t "$arg" 2>/dev/null; then
        echo -e "${YELLOW}$(t log.live)${NC}"
        tail -n 40 -f "$plik"
    else
        tail -n 80 "$plik"
    fi
}

zatrzymaj_sesje() {
    local cel="$1"
    if ! command -v tmux >/dev/null 2>&1; then
        echo -e "${RED}$(t sess.no_tmux)${NC}"
        return 1
    fi
    if [ -z "$cel" ] || [ "$cel" == "--wszystkie" ] || [ "$cel" == "all" ]; then
        local sesje
        sesje=$(tmux list-sessions -F '#{session_name}' 2>/dev/null | grep '^dl_' || true)
        if [ -z "$sesje" ]; then
            echo -e "${YELLOW}$(t sess.none)${NC}"
            return 0
        fi
        local s
        while IFS= read -r s; do
            tmux kill-session -t "$s" 2>/dev/null && echo -e "$(t sess.stopped "${BOLD}$s${NC}")"
        done <<< "$sesje"
        return 0
    fi
    if ! tmux has-session -t "$cel" 2>/dev/null; then
        echo -e "${RED}$(t sess.nosession "$cel")${NC}"
        return 1
    fi
    tmux kill-session -t "$cel" && echo -e "$(t sess.stopped "${BOLD}$cel${NC}")"
}

podlacz_sesje() {
    local cel="$1"
    if [ -z "$cel" ]; then
        echo -e "${RED}$(t sess.name)${NC}"
        return 1
    fi
    if ! tmux has-session -t "$cel" 2>/dev/null; then
        echo -e "${RED}$(t sess.nosession "$cel")${NC}"
        return 1
    fi
    tmux attach -t "$cel"
}

# ==============================================================================
# 1. ARCHIVE.ORG (aria2c)
# ==============================================================================
wykonaj_archive() {
    local ID="$1"
    local FILTER="$2"
    if [ -z "$ID" ]; then
        echo -e "${RED}[$(t msg.error)] $(t archive.id)${NC}"
        return 1
    fi
    zapewnij_narzedzie aria2c || return 1
    sprawdz_dysk
    local DEST="$DIR_ARCHIVE/$ID"
    mkdir -p "$DEST"

    echo -e "${CYAN}$(t archive.fetch "${BOLD}$ID${NC}")"
    local TMP_LIST
    TMP_LIST=$(mktemp) || return 1
    local TOTAL_BYTES
    TOTAL_BYTES=$(python3 - "$ID" "$FILTER" "$TMP_LIST" << 'ARCH_PY'
import sys, json, urllib.request

item_id = sys.argv[1]
flt = sys.argv[2].lower() if len(sys.argv) > 2 else ""
list_path = sys.argv[3]
meta_url = f"https://archive.org/metadata/{item_id}"

try:
    req = urllib.request.Request(meta_url, headers={"User-Agent": "UDM/1.0"})
    with urllib.request.urlopen(req, timeout=15) as resp:
        data = json.loads(resp.read().decode("utf-8"))
except Exception as e:
    sys.stderr.write(T(f"Błąd pobierania metadanych Archive.org: {e}\n", f"Failed to fetch Archive.org metadata: {e}\n"))
    sys.exit(1)

files = data.get("files", [])
skip_ext = (".xml", ".sqlite", ".torrent", "_meta.xml", "_files.xml")
total = 0
with open(list_path, "w", encoding="utf-8") as out:
    for f in files:
        name = f.get("name", "")
        if not name or any(name.endswith(ext) for ext in skip_ext):
            continue
        if flt and flt not in name.lower():
            continue
        try:
            total += int(f.get("size", 0) or 0)
        except (TypeError, ValueError):
            pass
        print(f"https://archive.org/download/{item_id}/{urllib.request.quote(name)}", file=out)

print(total)
ARCH_PY
)
    if [ -z "$TOTAL_BYTES" ] || [ ! -s "$TMP_LIST" ]; then
        echo -e "${YELLOW}$(t archive.none "$ID")${NC}"
        rm -f "$TMP_LIST"
        return 1
    fi

    local COUNT TOTAL_MB ROZMIAR
    COUNT=$(wc -l < "$TMP_LIST")
    TOTAL_MB=$((TOTAL_BYTES / 1048576))
    if [ "$TOTAL_MB" -ge 1024 ]; then
        ROZMIAR="$((TOTAL_MB / 1024)) GB"
    else
        ROZMIAR="$TOTAL_MB MB"
    fi
    echo -e "${GREEN}$(t archive.found "$COUNT" "$ROZMIAR" "$DEST")${NC}"
    if ! sprawdz_miejsce "$TOTAL_MB"; then
        rm -f "$TMP_LIST"
        return 1
    fi

    z_lockiem "$DEST" aria2c -c -x 8 -s 8 -j 4 -d "$DEST" -i "$TMP_LIST"
    local WYNIK=$?
    rm -f "$TMP_LIST"
    if [ "$WYNIK" -eq 0 ]; then
        powiadom "Archive.org: $(t notify.ok)" "$COUNT -> $DEST" ok
    else
        powiadom "Archive.org: $(t notify.fail)" "$ID ($(t notify.code "$WYNIK"))" blad
    fi
    return "$WYNIK"
}

# ==============================================================================
# 2. GOG.COM (gogdl)
# ==============================================================================
wybierz_i_pobierz_gog() {
    if ! zapewnij_gogdl >/dev/null; then
        echo -e "${RED}[$(t msg.error)] $(t gog.notool)${NC}"
        return 1
    fi
    local GOG_AUTH
    if ! GOG_AUTH=$(zapewnij_gog_auth); then
        echo -e "${RED}[$(t msg.error)] $(t gog.noauth)${NC}"
        return 1
    fi
    read -rp "$(t gog.query)" G_QUERY
    local SELECTED_ID
    SELECTED_ID=$(python3 - "$G_QUERY" "$GOG_AUTH" << 'GOG_SEL_PY'
import sys, os, json, time, unicodedata
import urllib.request

try:
    sys.stdout.reconfigure(encoding="utf-8")
    sys.stderr.reconfigure(encoding="utf-8")
except Exception:
    pass

EN = os.environ.get("POB_LANG") == "en"
def T(pl, en):
    return en if EN else pl

query = sys.argv[1].strip()
auth_path = sys.argv[2]
cache_path = os.path.expanduser("~/.cache/udm_gog_library.json")
os.makedirs(os.path.dirname(cache_path), exist_ok=True)

CLIENT_ID = "46899977096215655"
CLIENT_SECRET = "9d85c43b1482497dbbce61f6e4aa173a433796eeae2ca8c5f6129f2dc4de46d9"
UA = "gogdl/1.3.0 (Heroic Games Launcher)"

def norm(text):
    folded = unicodedata.normalize("NFKD", text or "")
    folded = "".join(ch for ch in folded if not unicodedata.combining(ch))
    folded = folded.casefold()
    return folded.replace("ł", "l").replace("ø", "o").replace("đ", "d")

def http_json(url, token=None, timeout=25):
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    if token:
        req.add_header("Authorization", "Bearer " + token)
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8"))

def load_token():
    with open(auth_path, "r", encoding="utf-8") as f:
        data = json.load(f)
    cred = data.get(CLIENT_ID)
    if not cred:
        return None
    try:
        expired = time.time() >= float(cred.get("loginTime", 0)) + float(cred.get("expires_in", 0)) - 60
    except (TypeError, ValueError):
        expired = True
    if expired:
        refresh = cred.get("refresh_token")
        if not refresh:
            return None
        url = ("https://auth.gog.com/token?client_id=%s&client_secret=%s"
               "&grant_type=refresh_token&refresh_token=%s"
               % (CLIENT_ID, CLIENT_SECRET, refresh))
        try:
            fresh = http_json(url)
            fresh["loginTime"] = time.time()
            data[CLIENT_ID] = fresh
            with open(auth_path, "w", encoding="utf-8") as f:
                json.dump(data, f)
            cred = fresh
        except Exception:
            return None
    return cred.get("access_token")

def fetch_library(token):
    owned_data = http_json("https://embed.gog.com/user/data/games", token)
    owned = set(str(x) for x in owned_data.get("owned", []))
    games = []
    page = 1
    while page <= 50:
        url = "https://embed.gog.com/account/getFilteredProducts?mediaType=1&page=%d" % page
        data = http_json(url, token)
        for product in data.get("products", []):
            pid = str(product.get("id", "")).strip()
            title = (product.get("title") or "").strip()
            if not pid or not title:
                continue
            if owned and pid not in owned:
                continue
            games.append({"id": pid, "title": title})
        total_pages = int(data.get("totalPages") or 1)
        if page >= total_pages:
            break
        page += 1
    return games

games = []
try:
    token = load_token()
    if not token:
        raise RuntimeError("no token")
    fetched = fetch_library(token)
    if not fetched:
        raise RuntimeError("empty library")
    games = fetched
    try:
        with open(cache_path, "w", encoding="utf-8") as f:
            json.dump(games, f, ensure_ascii=False, indent=2)
    except Exception:
        pass
except Exception:
    games = []
    if os.path.exists(cache_path):
        try:
            with open(cache_path, "r", encoding="utf-8") as f:
                games = json.load(f)
        except Exception:
            games = []

if not games:
    print(T("Nie udało się pobrać listy z GOG (sprawdź logowanie i połączenie).",
            "Could not fetch the GOG list (check your login and connection)."), file=sys.stderr)
    sys.exit(1)

q = norm(query)
filtered = sorted(
    [g for g in games if not q or q in norm(g["title"]) or q in norm(g["id"])],
    key=lambda g: norm(g["title"])
)

if not filtered:
    print(T(f"Nie znaleziono na koncie GOG gier pasujących do: '{query}'.",
            f"No GOG games on your account match: '{query}'."), file=sys.stderr)
    sys.exit(1)

print("", file=sys.stderr)
print(f"{'NR':<4} | {T('TYTUŁ NA KONCIE GOG', 'GOG ACCOUNT TITLE'):<44} | {'GOG ID'}", file=sys.stderr)
print("-" * 70, file=sys.stderr)
for idx, g in enumerate(filtered, 1):
    print(f"{idx:<4} | {g['title'][:44]:<44} | {g['id']}", file=sys.stderr)

print("", file=sys.stderr)
sys.stderr.write(T("Podaj NUMER z listy (lub wklej GOG ID, Enter = anuluj): ", "Enter a NUMBER (or paste a GOG ID, Enter = cancel): "))
sys.stderr.flush()
with open("/dev/tty", "r", encoding="utf-8") as tty:
    choice = tty.readline().strip()

if not choice:
    sys.exit(0)
if choice.isdigit() and 1 <= int(choice) <= len(filtered):
    chosen = filtered[int(choice) - 1]
    print(T(f"Wybrano: {chosen['title']} (ID: {chosen['id']})", f"Selected: {chosen['title']} (ID: {chosen['id']})"), file=sys.stderr)
    print(chosen["id"])
else:
    print(choice)
GOG_SEL_PY
)
    [ -z "$SELECTED_ID" ] && return 0

    read -rp "$(t gog.os)" G_OS
    G_OS="${G_OS:-windows}"
    read -rp "$(t gog.lang)" G_LANG
    G_LANG="${G_LANG:-pl}"

    if pytaj_o_tlo; then
        uruchom_w_tle gog "$SELECTED_ID" "$G_OS" "$G_LANG"
    else
        wykonaj_gog "$SELECTED_ID" "$G_OS" "$G_LANG"
    fi
}

wykonaj_gog() {
    local GAME_ID="$1"
    local OS="${2:-windows}"
    local GOG_LANG="${3:-pl}"
    if [ -z "$GAME_ID" ]; then
        echo -e "${RED}[$(t msg.error)] $(t gog.id)${NC}"
        return 1
    fi
    local GOGDL_BIN GOG_AUTH
    if ! GOGDL_BIN=$(zapewnij_gogdl); then
        echo -e "${RED}[$(t msg.error)] $(t gog.notool)${NC}"
        return 1
    fi
    if ! GOG_AUTH=$(zapewnij_gog_auth); then
        echo -e "${RED}[$(t msg.error)] $(t gog.noauth)${NC}"
        return 1
    fi
    sprawdz_dysk
    sprawdz_miejsce || return 1
    mkdir -p "$DIR_GOG"

    echo -e "${GREEN}$(t gog.files "$GAME_ID" "$OS" "$GOG_LANG" "$DIR_GOG")${NC}"
    local WYNIK
    z_lockiem "$DIR_GOG/$GAME_ID" "$GOGDL_BIN" --auth-config-path "$GOG_AUTH" \
        download "$GAME_ID" --platform "$OS" --lang "$GOG_LANG" --path "$DIR_GOG"
    WYNIK=$?

    if [ "$WYNIK" -eq 0 ]; then
        powiadom "GOG: $(t notify.ok)" "$GAME_ID ($OS/$GOG_LANG)" ok
    else
        powiadom "GOG: $(t notify.fail)" "$GAME_ID ($(t notify.code "$WYNIK"))" blad
    fi
    return "$WYNIK"
}

# ==============================================================================
# 3. STEAM (steamcmd)
# ==============================================================================
wybierz_i_pobierz_steam() {
    zapewnij_narzedzie steamcmd || return 1
    read -rp "$(t steam.query)" S_QUERY
    local SELECTED_ID
    SELECTED_ID=$(python3 - "$S_QUERY" "$DIR_STEAM" << 'STEAM_SEL_PY'
import sys, os, json, re, glob, urllib.request

EN = os.environ.get("POB_LANG") == "en"
def T(pl, en):
    return en if EN else pl

query = sys.argv[1].strip().lower()
steam_dir = sys.argv[2]
cache_path = os.path.expanduser("~/.cache/udm_steam_library.json")
os.makedirs(os.path.dirname(cache_path), exist_ok=True)

games_map = {}

if os.path.exists(cache_path):
    try:
        with open(cache_path, "r", encoding="utf-8") as f:
            for item in json.load(f):
                games_map[str(item["id"])] = item["title"]
    except Exception:
        pass

for acf in glob.glob(os.path.join(steam_dir, "steamapps", "appmanifest_*.acf")):
    try:
        with open(acf, "r", encoding="utf-8", errors="ignore") as f:
            txt = f.read()
        m_id = re.search(r'"appid"\s+"(\d+)"', txt)
        m_name = re.search(r'"name"\s+"([^"]+)"', txt)
        if m_id and m_name:
            games_map[m_id.group(1)] = m_name.group(1)
    except Exception:
        pass

if query:
    try:
        url = f"https://store.steampowered.com/api/storesearch/?term={urllib.request.quote(query)}&l=polish&cc=PL"
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
        with urllib.request.urlopen(req, timeout=8) as resp:
            data = json.loads(resp.read().decode("utf-8"))
            for item in data.get("items", []):
                aid = str(item.get("id", ""))
                name = item.get("name", "")
                if aid and name:
                    games_map[aid] = name
    except Exception:
        pass

if games_map:
    try:
        with open(cache_path, "w", encoding="utf-8") as f:
            json.dump([{"id": k, "title": v} for k, v in games_map.items()], f, ensure_ascii=False, indent=2)
    except Exception:
        pass

games = [{"id": k, "title": v} for k, v in games_map.items()]
filtered = sorted(
    [g for g in games if not query or query in g["title"].lower() or query in g["id"]],
    key=lambda x: x["title"].lower()
)

if not filtered:
    sys.stderr.write(T("Brak wyników w cache/Steam. Wpisz bezpośrednio AppID gry Steam (lub Enter = anuluj): ", "No results in cache/Steam. Type the Steam AppID directly (or Enter = cancel): "))
    sys.stderr.flush()
    with open("/dev/tty", "r", encoding="utf-8") as tty:
        direct = tty.readline().strip()
    if direct:
        print(direct)
    sys.exit(0)

print("", file=sys.stderr)
print(f"{'NR':<4} | {T('TYTUŁ STEAM', 'STEAM TITLE'):<46} | {'APP ID'}", file=sys.stderr)
print("-" * 68, file=sys.stderr)
for idx, g in enumerate(filtered[:40], 1):
    print(f"{idx:<4} | {g['title'][:46]:<46} | {g['id']}", file=sys.stderr)
if len(filtered) > 40:
    print(T(f"... wyświetlono pierwsze 40 z {len(filtered)} dopasowań", f"... showing the first 40 of {len(filtered)} matches"), file=sys.stderr)

print("", file=sys.stderr)
sys.stderr.write(T("Podaj NUMER z listy (lub wpisz AppID ręcznie, Enter = anuluj): ", "Enter a NUMBER (or type the AppID manually, Enter = cancel): "))
sys.stderr.flush()
with open("/dev/tty", "r", encoding="utf-8") as tty:
    choice = tty.readline().strip()

if not choice:
    sys.exit(0)
if choice.isdigit() and 1 <= int(choice) <= min(len(filtered), 40):
    chosen = filtered[int(choice) - 1]
    print(T(f"Wybrano: {chosen['title']} (AppID: {chosen['id']})", f"Selected: {chosen['title']} (AppID: {chosen['id']})"), file=sys.stderr)
    print(chosen["id"])
else:
    print(choice)
STEAM_SEL_PY
)
    [ -z "$SELECTED_ID" ] && return 0

    if pytaj_o_tlo; then
        uruchom_w_tle steam "$SELECTED_ID"
    else
        wykonaj_steam "$SELECTED_ID"
    fi
}

wykonaj_steam() {
    local APP_ID="$1"
    if [ -z "$APP_ID" ]; then
        echo -e "${RED}[$(t msg.error)] $(t steam.id)${NC}"
        return 1
    fi
    zapewnij_narzedzie steamcmd || return 1
    sprawdz_dysk
    sprawdz_miejsce || return 1
    mkdir -p "$DIR_STEAM"

    local login="${STEAM_USER:-}"
    if [ -z "$login" ]; then
        read -rp "$(t steam.login)" login
        [ -z "$login" ] && { echo -e "${RED}[$(t msg.error)] $(t steam.loginreq)${NC}"; return 1; }
        read -rp "$(t steam.remember)" zapamietaj
        [[ "$zapamietaj" =~ ^[tTyY]$ ]] && zapisz_klucz STEAM_USER "$login"
    fi

    echo -e "${GREEN}$(t steam.dl "$APP_ID" "$DIR_STEAM")${NC}"
    z_lockiem "$DIR_STEAM/$APP_ID" steamcmd +force_install_dir "$DIR_STEAM" +login "$login" +app_update "$APP_ID" validate +quit
    local WYNIK=$?
    if [ "$WYNIK" -eq 0 ]; then
        powiadom "Steam: $(t notify.ok)" "AppID $APP_ID" ok
    else
        powiadom "Steam: $(t notify.fail)" "AppID $APP_ID ($(t notify.code "$WYNIK"))" blad
    fi
    return "$WYNIK"
}

# ==============================================================================
# 4. EPIC GAMES STORE (legendary)
# ==============================================================================
wybierz_i_pobierz_epic() {
    zapewnij_narzedzie legendary || return 1
    echo -e "${YELLOW}$(t epic.fetch)${NC}"
    read -rp "$(t epic.query)" E_QUERY
    local SELECTED_ID
    SELECTED_ID=$(python3 - "$E_QUERY" << 'EPIC_SEL_PY'
import sys, os, json, subprocess

EN = os.environ.get("POB_LANG") == "en"
def T(pl, en):
    return en if EN else pl

query = sys.argv[1].strip().lower()
cache_path = os.path.expanduser("~/.cache/udm_epic_library.json")
os.makedirs(os.path.dirname(cache_path), exist_ok=True)

games = []
try:
    out = subprocess.check_output(["legendary", "list", "--json"], text=True, stderr=subprocess.DEVNULL)
    raw = json.loads(out)
    for item in raw:
        app_name = item.get("app_name") or item.get("asset_infos", {}).get("Windows", {}).get("app_name", "")
        title = item.get("app_title") or item.get("metadata", {}).get("title") or app_name
        if app_name:
            games.append({"id": str(app_name), "title": str(title)})
except Exception:
    pass

if not games and os.path.exists(cache_path):
    try:
        with open(cache_path, "r", encoding="utf-8") as f:
            games = json.load(f)
    except Exception:
        pass
elif games:
    try:
        with open(cache_path, "w", encoding="utf-8") as f:
            json.dump(games, f, ensure_ascii=False, indent=2)
    except Exception:
        pass

if not games:
    print(T("Nie udało się pobrać listy z Epic Games (sprawdź 'legendary auth').", "Could not fetch the Epic Games list (check 'legendary auth')."), file=sys.stderr)
    sys.exit(1)

filtered = sorted(
    [g for g in games if not query or query in g["title"].lower() or query in g["id"].lower()],
    key=lambda x: x["title"].lower()
)

if not filtered:
    print(T(f"Nie znaleziono na koncie Epic gier pasujących do: '{query}'.", f"No Epic games on your account match: '{query}'."), file=sys.stderr)
    sys.exit(1)

print("", file=sys.stderr)
print(f"{'NR':<4} | {T('TYTUŁ NA KONCIE EPIC GAMES', 'EPIC GAMES ACCOUNT TITLE'):<44} | {'APP NAME'}", file=sys.stderr)
print("-" * 76, file=sys.stderr)
for idx, g in enumerate(filtered, 1):
    print(f"{idx:<4} | {g['title'][:44]:<44} | {g['id']}", file=sys.stderr)

print("", file=sys.stderr)
sys.stderr.write(T("Podaj NUMER z listy (lub wklej AppName, Enter = anuluj): ", "Enter a NUMBER (or paste the AppName, Enter = cancel): "))
sys.stderr.flush()
with open("/dev/tty", "r", encoding="utf-8") as tty:
    choice = tty.readline().strip()

if not choice:
    sys.exit(0)
if choice.isdigit() and 1 <= int(choice) <= len(filtered):
    chosen = filtered[int(choice) - 1]
    print(T(f"Wybrano: {chosen['title']} ({chosen['id']})", f"Selected: {chosen['title']} ({chosen['id']})"), file=sys.stderr)
    print(chosen["id"])
else:
    print(choice)
EPIC_SEL_PY
)
    [ -z "$SELECTED_ID" ] && return 0

    if pytaj_o_tlo; then
        uruchom_w_tle epic "$SELECTED_ID"
    else
        wykonaj_epic "$SELECTED_ID"
    fi
}

wykonaj_epic() {
    local APP_NAME="$1"
    if [ -z "$APP_NAME" ]; then
        echo -e "${RED}[$(t msg.error)] $(t epic.id)${NC}"
        return 1
    fi
    zapewnij_narzedzie legendary || return 1
    sprawdz_dysk
    sprawdz_miejsce || return 1
    mkdir -p "$DIR_EPIC"
    echo -e "${GREEN}$(t epic.dl "$APP_NAME" "$DIR_EPIC")${NC}"
    z_lockiem "$DIR_EPIC/$APP_NAME" legendary install "$APP_NAME" --base-path "$DIR_EPIC" -y
    local WYNIK=$?
    if [ "$WYNIK" -eq 0 ]; then
        powiadom "Epic: $(t notify.ok)" "$APP_NAME" ok
    else
        powiadom "Epic: $(t notify.fail)" "$APP_NAME ($(t notify.code "$WYNIK"))" blad
    fi
    return "$WYNIK"
}

# ==============================================================================
# 5. AMAZON GAMES (nile)
# ==============================================================================
wybierz_i_pobierz_amazon() {
    zapewnij_narzedzie nile || return 1
    echo -e "${YELLOW}$(t amazon.sync)${NC}"
    nile library sync >/dev/null 2>&1 || true

    read -rp "$(t amazon.query)" A_QUERY
    local SELECTED_ID
    SELECTED_ID=$(python3 - "$A_QUERY" << 'AMZ_SEL_PY'
import sys, os, json

EN = os.environ.get("POB_LANG") == "en"
def T(pl, en):
    return en if EN else pl

query = sys.argv[1].strip().lower()
lib_path = os.path.expanduser("~/.config/nile/library.json")

if not os.path.exists(lib_path):
    print(T("Brak pliku ~/.config/nile/library.json (zaloguj się przez: nile auth --login).", "Missing ~/.config/nile/library.json (log in with: nile auth --login)."), file=sys.stderr)
    sys.exit(1)

with open(lib_path, "r", encoding="utf-8") as f:
    raw = json.load(f)

games = []
for item in raw:
    prod = item.get("product", {})
    gid = prod.get("id") or item.get("id")
    title = prod.get("title") or item.get("title") or gid
    if gid:
        games.append({"id": str(gid), "title": str(title)})

filtered = sorted(
    [g for g in games if not query or query in g["title"].lower() or query in g["id"].lower()],
    key=lambda x: x["title"].lower()
)

if not filtered:
    print(T(f"Nie znaleziono gier Amazon pasujących do: '{query}'.", f"No Amazon games match: '{query}'."), file=sys.stderr)
    sys.exit(1)

print("", file=sys.stderr)
print(f"{'NR':<4} | {T('TYTUŁ NA KONCIE AMAZON GAMES', 'AMAZON GAMES ACCOUNT TITLE'):<42} | {'GAME ID'}", file=sys.stderr)
print("-" * 82, file=sys.stderr)
for idx, g in enumerate(filtered, 1):
    print(f"{idx:<4} | {g['title'][:42]:<42} | {g['id']}", file=sys.stderr)

print("", file=sys.stderr)
sys.stderr.write(T("Podaj NUMER z listy (lub wklej GameID, Enter = anuluj): ", "Enter a NUMBER (or paste the GameID, Enter = cancel): "))
sys.stderr.flush()
with open("/dev/tty", "r", encoding="utf-8") as tty:
    choice = tty.readline().strip()

if not choice:
    sys.exit(0)
if choice.isdigit() and 1 <= int(choice) <= len(filtered):
    chosen = filtered[int(choice) - 1]
    print(T(f"Wybrano: {chosen['title']} ({chosen['id']})", f"Selected: {chosen['title']} ({chosen['id']})"), file=sys.stderr)
    print(chosen["id"])
else:
    print(choice)
AMZ_SEL_PY
)
    [ -z "$SELECTED_ID" ] && return 0

    if pytaj_o_tlo; then
        uruchom_w_tle amazon "$SELECTED_ID"
    else
        wykonaj_amazon "$SELECTED_ID"
    fi
}

wykonaj_amazon() {
    local GAME_ID="$1"
    if [ -z "$GAME_ID" ]; then
        echo -e "${RED}[$(t msg.error)] $(t amazon.id)${NC}"
        return 1
    fi
    zapewnij_narzedzie nile || return 1
    sprawdz_dysk
    sprawdz_miejsce || return 1
    mkdir -p "$DIR_AMAZON"
    echo -e "${GREEN}$(t amazon.dl "$GAME_ID" "$DIR_AMAZON")${NC}"
    z_lockiem "$DIR_AMAZON/$GAME_ID" nile install "$GAME_ID" --base-path "$DIR_AMAZON"
    local WYNIK=$?
    if [ "$WYNIK" -eq 0 ]; then
        powiadom "Amazon Games: $(t notify.ok)" "$GAME_ID" ok
    else
        powiadom "Amazon Games: $(t notify.fail)" "$GAME_ID ($(t notify.code "$WYNIK"))" blad
    fi
    return "$WYNIK"
}

# ==============================================================================
# 6. LINKI BEZPOŚREDNIE / TORRENTY (aria2c)
# ==============================================================================
wykonaj_aria() {
    local TARGET="$1"
    if [ -z "$TARGET" ]; then
        echo -e "${RED}[$(t msg.error)] $(t aria.id)${NC}"
        return 1
    fi
    zapewnij_narzedzie aria2c || return 1
    sprawdz_dysk
    sprawdz_miejsce || return 1
    mkdir -p "$DIR_ARIA"
    local WYNIK
    if [ -f "$TARGET" ] && [[ "$TARGET" != *.torrent ]]; then
        echo -e "${GREEN}$(t aria.batch "$TARGET" "$DIR_ARIA")${NC}"
        z_lockiem "$DIR_ARIA" aria2c -c -x "$ARIA_CONN" -s "$ARIA_CONN" -j 4 -d "$DIR_ARIA" -i "$TARGET"
        WYNIK=$?
    else
        echo -e "${GREEN}$(t aria.single "$TARGET" "$DIR_ARIA")${NC}"
        z_lockiem "$DIR_ARIA" aria2c -c -x "$ARIA_CONN" -s "$ARIA_CONN" --seed-time=0 -d "$DIR_ARIA" "$TARGET"
        WYNIK=$?
    fi
    if [ "$WYNIK" -eq 0 ]; then
        powiadom "$(t notify.ok)" "$TARGET -> $DIR_ARIA" ok
    else
        powiadom "$(t notify.fail)" "$TARGET ($(t notify.code "$WYNIK"))" blad
    fi
    return "$WYNIK"
}

# ==============================================================================
# 7. WIDEO / AUDIO (yt-dlp: YouTube, CDA.pl i inne)
# ==============================================================================
wykonaj_media() {
    local URL="$1"
    local MODE="${2:-wideo}"
    if [ -z "$URL" ]; then
        echo -e "${RED}[$(t msg.error)] $(t media.url)${NC}"
        return 1
    fi
    zapewnij_narzedzie yt-dlp || return 1
    zapewnij_narzedzie ffmpeg || return 1
    sprawdz_dysk
    sprawdz_miejsce || return 1
    local WYNIK
    if [ "$MODE" == "mp3" ]; then
        mkdir -p "$DIR_MEDIA/mp3"
        echo -e "${GREEN}$(t media.mp3 "$DIR_MEDIA/mp3")${NC}"
        z_lockiem "$DIR_MEDIA/mp3" yt-dlp -x --audio-format mp3 --audio-quality 0 -o "$DIR_MEDIA/mp3/%(title)s.%(ext)s" "$URL"
        WYNIK=$?
    else
        mkdir -p "$DIR_MEDIA/wideo"
        echo -e "${GREEN}$(t media.video "$DIR_MEDIA/wideo")${NC}"
        local FORMAT="bv*+ba/b"
        case "$YT_QUALITY" in
            1080|720|480|360) FORMAT="bv*[height<=$YT_QUALITY]+ba/b[height<=$YT_QUALITY]" ;;
        esac
        z_lockiem "$DIR_MEDIA/wideo" yt-dlp -f "$FORMAT" --merge-output-format mp4 -o "$DIR_MEDIA/wideo/%(title)s.%(ext)s" "$URL"
        WYNIK=$?
    fi
    if [ "$WYNIK" -eq 0 ]; then
        powiadom "$(t notify.ok)" "$URL" ok
    else
        powiadom "$(t notify.fail)" "$URL ($(t notify.code "$WYNIK"))" blad
    fi
    return "$WYNIK"
}

# ==============================================================================
# 8. STATUS ZADAŃ W TLE (tmux) I MIEJSCA NA DYSKU
# ==============================================================================
pokaz_status() {
    echo -e "${CYAN}$(t status.title "$MOUNT_POINT")${NC}"
    if [ -d "$MOUNT_POINT" ]; then
        df -h "$MOUNT_POINT" | awk 'NR==1 || NR==2 {print "  " $0}'
    else
        echo -e "  ${YELLOW}$(t status.nodir "$MOUNT_POINT")${NC}"
    fi
    echo ""

    if ! command -v tmux >/dev/null 2>&1; then
        echo -e "${YELLOW}$(t status.notmux)${NC}"
        echo -e "$(t status.install "${CYAN}sudo apt install tmux${NC}")"
        return 0
    fi

    python3 - << 'STATUS_PY'
import subprocess, os, json, re

EN = os.environ.get("POB_LANG") == "en"
def T(pl, en):
    return en if EN else pl

titles = {}

# Wczytanie cache GOG, Steam i Epic
for fname in ("udm_gog_library.json", "udm_steam_library.json", "udm_epic_library.json"):
    p = os.path.expanduser(f"~/.cache/{fname}")
    if os.path.exists(p):
        try:
            with open(p, "r", encoding="utf-8") as f:
                for item in json.load(f):
                    if item.get("id") and item.get("title"):
                        titles[str(item["id"])] = item["title"]
        except Exception:
            pass

# Wczytanie biblioteki Amazon Games (nile)
nile_lib = os.path.expanduser("~/.config/nile/library.json")
if os.path.exists(nile_lib):
    try:
        with open(nile_lib, "r", encoding="utf-8") as f:
            for item in json.load(f):
                prod = item.get("product", {})
                gid = prod.get("id") or item.get("id")
                title = prod.get("title") or item.get("title")
                if gid and title:
                    titles[str(gid)] = title
    except Exception:
        pass

try:
    sessions = subprocess.check_output(["tmux", "list-sessions", "-F", "#{session_name}"], text=True, stderr=subprocess.DEVNULL).splitlines()
except Exception:
    sessions = []

dl_sessions = [s for s in sessions if s.startswith("dl_")]
if not dl_sessions:
    print(T("Brak aktywnych zadań pobierania w tle.", "No active background downloads."))
else:
    print(T(f"Aktywne sesje w tle ({len(dl_sessions)}):", f"Active background sessions ({len(dl_sessions)}):"))
    for s in dl_sessions:
        try:
            pane = subprocess.check_output(["tmux", "capture-pane", "-p", "-t", s], text=True, stderr=subprocess.DEVNULL)
            lines = [l.strip() for l in pane.splitlines() if l.strip()]
        except Exception:
            lines = []
        last_line = lines[-1] if lines else "(brak wyjścia)"
        target_info = s
        if lines:
            m_id = re.search(r"(?:gog|steam|epic|amazon|prime|archive)\s+([A-Za-z0-9._-]+)", lines[0])
            if m_id:
                gid = m_id.group(1)
                t = titles.get(gid, "")
                target_info = f"{t} ({gid})" if t else gid
        print(f"  - [{s}] {target_info}")
        print(f"    {T('Ostatni log', 'Last log')}: {last_line[:95]}")
STATUS_PY
    echo ""
    echo -e "$(t status.hint "${CYAN}$NAZWA log <sesja>${NC}" "${CYAN}$NAZWA stop <sesja|--wszystkie>${NC}")"
}

# ==============================================================================
# POMOC (CLI)
# ==============================================================================
pokaz_pomoc() {
    echo -e "${BOLD}$(t help.title)${NC}"
    printf "  ${GREEN}%-48s${NC} -> %s\n" "$NAZWA" "$(t help.menu)"
    printf "  ${GREEN}%-48s${NC} -> %s\n" "$NAZWA archive <ID> [filtr] [--bg]" "$(t help.archive)"
    printf "  ${GREEN}%-48s${NC} -> %s\n" "$NAZWA gog [ID] [system] [język]" "$(t help.gog)"
    printf "  ${GREEN}%-48s${NC} -> %s\n" "$NAZWA steam [AppID] [--bg]" "$(t help.steam)"
    printf "  ${GREEN}%-48s${NC} -> %s\n" "$NAZWA epic [AppName] [--bg]" "$(t help.epic)"
    printf "  ${GREEN}%-48s${NC} -> %s\n" "$NAZWA amazon [GameID] [--bg]" "$(t help.amazon)"
    printf "  ${GREEN}%-48s${NC} -> %s\n" "$NAZWA aria <URL|magnet|plik> [--bg]" "$(t help.aria)"
    printf "  ${GREEN}%-48s${NC} -> %s\n" "$NAZWA yt <URL> [wideo|mp3] [--bg]" "$(t help.yt)"
    printf "  ${GREEN}%-48s${NC} -> %s\n" "$NAZWA dysk" "$(t help.disk)"
    printf "  ${GREEN}%-48s${NC} -> %s\n" "$NAZWA status" "$(t help.status)"
    printf "  ${GREEN}%-48s${NC} -> %s\n" "$NAZWA logi" "$(t help.logs)"
    printf "  ${GREEN}%-48s${NC} -> %s\n" "$NAZWA log <sesja>" "$(t help.log)"
    printf "  ${GREEN}%-48s${NC} -> %s\n" "$NAZWA stop <sesja|--wszystkie>" "$(t help.stop)"
    printf "  ${GREEN}%-48s${NC} -> %s\n" "$NAZWA attach <sesja>" "$(t help.attach)"
    printf "  ${GREEN}%-48s${NC} -> %s\n" "$NAZWA doctor" "$(t help.doctor)"
    printf "  ${GREEN}%-48s${NC} -> %s\n" "$NAZWA config" "$(t help.config "$CONFIG_FILE")"
    printf "  ${GREEN}%-48s${NC} -> %s\n" "$NAZWA jezyk [pl|en]" "$(t help.lang)"
    echo ""
    echo -e "${BOLD}$(t help.keys "MOUNT_POINT, MIN_FREE_GB, DOMYSLNIE_BG (t/n), YT_QUALITY, ARIA_CONN, STEAM_USER, JEZYK, GOGDL_BIN, GOG_AUTH_FILE")${NC}"
}

# ==============================================================================
# TRYB CLI (ARGUMENTY)
# ==============================================================================
if [ $# -gt 0 ]; then
    HAS_BG=0
    ARGS=()
    for arg in "$@"; do
        if [ "$arg" == "--bg" ]; then
            HAS_BG=1
        else
            ARGS+=("$arg")
        fi
    done

    if [ "$HAS_BG" -eq 1 ]; then
        if [ "${#ARGS[@]}" -eq 0 ]; then
            echo -e "${RED}$(t cli.bgusage)${NC}"
            exit 1
        fi
        uruchom_w_tle "${ARGS[@]}"
        exit $?
    fi

    case "${ARGS[0]}" in
        archive)
            wykonaj_archive "${ARGS[1]}" "${ARGS[2]}"
            ;;
        gog)
            sprawdz_dysk
            if [ -z "${ARGS[1]}" ]; then
                wybierz_i_pobierz_gog
            else
                # Zgodność ze starym CLI: "gog <ID> pliki|instalka [system] [język]"
                GOG_ARG_OS="${ARGS[2]}"
                GOG_ARG_LANG="${ARGS[3]}"
                if [ "$GOG_ARG_OS" == "pliki" ] || [ "$GOG_ARG_OS" == "instalka" ]; then
                    GOG_ARG_OS="${ARGS[3]}"
                    GOG_ARG_LANG="${ARGS[4]}"
                fi
                wykonaj_gog "${ARGS[1]}" "$GOG_ARG_OS" "$GOG_ARG_LANG"
            fi
            ;;
        steam)
            sprawdz_dysk
            if [ -z "${ARGS[1]}" ]; then
                wybierz_i_pobierz_steam
            else
                wykonaj_steam "${ARGS[1]}"
            fi
            ;;
        epic)
            sprawdz_dysk
            if [ -z "${ARGS[1]}" ]; then
                wybierz_i_pobierz_epic
            else
                wykonaj_epic "${ARGS[1]}"
            fi
            ;;
        amazon|prime)
            sprawdz_dysk
            if [ -z "${ARGS[1]}" ]; then
                wybierz_i_pobierz_amazon
            else
                wykonaj_amazon "${ARGS[1]}"
            fi
            ;;
        aria|link)
            wykonaj_aria "${ARGS[1]}"
            ;;
        yt|cda|media)
            wykonaj_media "${ARGS[1]}" "${ARGS[2]}"
            ;;
        dysk|disk)
            wybierz_dysk_docelowy
            ;;
        status|kolejka)
            pokaz_status
            ;;
        logi|logs)
            pokaz_logi
            ;;
        log)
            pokaz_log "${ARGS[1]}"
            ;;
        stop|zatrzymaj)
            zatrzymaj_sesje "${ARGS[1]}"
            ;;
        attach|podlacz)
            podlacz_sesje "${ARGS[1]}"
            ;;
        doctor|diagnostyka)
            sprawdz_zaleznosci
            ;;
        config|konfiguracja)
            edytuj_config
            ;;
        jezyk|język|lang|language)
            ustaw_jezyk "${ARGS[1]}"
            ;;
        -h|--help|help|pomoc)
            pokaz_pomoc
            ;;
        *)
            echo -e "${RED}$(t cli.unknown "${ARGS[0]}")${NC}"
            echo "$(t cli.hint)"
            exit 1
            ;;
    esac
    exit $?
fi

# ==============================================================================
# INTERAKTYWNE MENU GŁÓWNE
# ==============================================================================
while true; do
    echo -e "${BOLD}\033[38;5;51m  $(t menu.brand)${NC}"
    echo -e "${BOLD}  $(t menu.title "$MOUNT_POINT")${NC}"
    echo -e "  ${CYAN}$(t menu.tagline)${NC}"
    echo ""
    printf "  ${BOLD}1)${NC} %-18s ${CYAN}%s${NC}\n" "$(t menu.1)" "$(t menu.1d)"
    printf "  ${BOLD}2)${NC} %-18s ${CYAN}%s${NC}\n" "$(t menu.2)" "$(t menu.2d)"
    printf "  ${BOLD}3)${NC} %-18s ${CYAN}%s${NC}\n" "$(t menu.3)" "$(t menu.3d)"
    printf "  ${BOLD}4)${NC} %-18s ${CYAN}%s${NC}\n" "$(t menu.4)" "$(t menu.4d)"
    printf "  ${BOLD}5)${NC} %-18s ${CYAN}%s${NC}\n" "$(t menu.5)" "$(t menu.5d)"
    printf "  ${BOLD}6)${NC} %-18s ${CYAN}%s${NC}\n" "$(t menu.6)" "$(t menu.6d)"
    printf "  ${BOLD}7)${NC} %-18s ${CYAN}%s${NC}\n" "$(t menu.7)" "$(t menu.7d)"
    printf "  ${BOLD}8)${NC} %-18s ${CYAN}%s${NC}\n" "$(t menu.8)" "$(t menu.8d)"
    printf "  ${BOLD}9)${NC} %-18s ${CYAN}%s${NC}\n" "$(t menu.9)" "$(t menu.9d)"
    printf "  ${BOLD}d)${NC} %-18s ${CYAN}%s${NC}\n" "$(t menu.d)" "$(t menu.dd "$MOUNT_POINT")"
    printf "  ${BOLD}l)${NC} %-18s ${CYAN}%s${NC}\n" "$(t menu.l)" "$(t menu.ld)"
    printf "  ${BOLD}s)${NC} %-18s ${CYAN}%s${NC}\n" "$(t menu.s)" "$(t menu.sd)"
    printf "  ${BOLD}k)${NC} %-18s ${CYAN}%s${NC}\n" "$(t menu.k)" "$(t menu.kd)"
    printf "  ${BOLD}c)${NC} %-18s ${CYAN}%s${NC}\n" "$(t menu.c)" "$(t menu.cd "$CONFIG_FILE")"
    printf "  ${BOLD}j)${NC} %-18s ${CYAN}%s${NC}\n" "$(t menu.j)" "$(t menu.jd "$JEZYK")"
    printf "  ${BOLD}h)${NC} %-18s ${CYAN}%s${NC}\n" "$(t menu.h)" "$(t menu.hd)"
    printf "  ${BOLD}0)${NC} %s\n" "$(t menu.0)"
    echo ""
    read -rp "$(t menu.prompt)" OPT

    case "$OPT" in
        1)
            read -rp "$(t menu.archive_id)" A_ID
            read -rp "$(t menu.archive_filter)" A_FLT
            if pytaj_o_tlo; then
                uruchom_w_tle archive "$A_ID" "$A_FLT"
            else
                wykonaj_archive "$A_ID" "$A_FLT"
            fi
            ;;
        2)
            echo -e "${YELLOW}--- GOG.COM (gogdl) ---${NC}"
            wybierz_i_pobierz_gog
            ;;
        3)
            echo -e "${YELLOW}--- STEAM (steamcmd) ---${NC}"
            wybierz_i_pobierz_steam
            ;;
        4)
            echo -e "${YELLOW}--- EPIC GAMES STORE (legendary) ---${NC}"
            wybierz_i_pobierz_epic
            ;;
        5)
            read -rp "$(t menu.link)" L_URL
            if pytaj_o_tlo; then
                uruchom_w_tle aria "$L_URL"
            else
                wykonaj_aria "$L_URL"
            fi
            ;;
        6)
            read -rp "$(t menu.video)" V_URL
            if pytaj_o_tlo; then
                uruchom_w_tle yt "$V_URL" wideo
            else
                wykonaj_media "$V_URL" wideo
            fi
            ;;
        7)
            read -rp "$(t menu.mp3)" M_URL
            if pytaj_o_tlo; then
                uruchom_w_tle yt "$M_URL" mp3
            else
                wykonaj_media "$M_URL" mp3
            fi
            ;;
        8)
            pokaz_status
            ;;
        9)
            echo -e "${YELLOW}--- AMAZON GAMES (nile) ---${NC}"
            wybierz_i_pobierz_amazon
            ;;
        d|D)
            wybierz_dysk_docelowy
            ;;
        l|L)
            pokaz_logi
            read -rp "$(t menu.logsel)" LOG_SEL
            [ -n "$LOG_SEL" ] && pokaz_log "$LOG_SEL"
            ;;
        s|S)
            zatrzymaj_sesje "--wszystkie"
            ;;
        k|K)
            sprawdz_zaleznosci
            ;;
        c|C)
            edytuj_config
            ;;
        j|J)
            ustaw_jezyk
            ;;
        h|H)
            pokaz_pomoc
            ;;
        0)
            echo "$(t menu.bye)"
            exit 0
            ;;
        *)
            echo -e "${RED}$(t menu.invalid)${NC}"
            ;;
    esac
    echo ""
done
