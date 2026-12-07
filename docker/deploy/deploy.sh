#!/bin/sh
# Nahraje šablonu a plugin na ostrý web pneukarnik.cz přes FTPS. Od přepnutí (docs/prepnuti.md) je
# ostrým webem bývalá testovací kopie, proto adresář /public_html/test. Mění jen adresáře šablony
# a pluginu: databáze ani wp-content/uploads se nedotkne, data Zákazníků jsou tam. Nahrává se jen
# čistý main, aby na server nešlo nic, co není v gitu. Spouští se make deploy (heslo se vyžádá
# interaktivně), přístup jde přepsat přes HOST=… FTP_USER=… REMOTE=… make deploy.
set -eu

HOST=${HOST:-ftp.pneukarnik.cz}
FTP_USER=${FTP_USER:-vdvorak.pneukarnik.cz}
REMOTE=${REMOTE:-/public_html/test}
PORT=${PORT:-21}

command -v lftp >/dev/null 2>&1 || {
	echo "Chybí lftp (Debian/Ubuntu: apt install lftp, macOS: brew install lftp)" >&2
	exit 1
}

cd "$(git rev-parse --show-toplevel)"

DIRS="wp-content/themes/pneukarnik wp-content/plugins/pneukarnik-booking"

if [ "$(git rev-parse --abbrev-ref HEAD)" != main ]; then
	echo "Nasazuje se jen main, teď je $(git rev-parse --abbrev-ref HEAD)." >&2
	exit 1
fi
# mirror nahraje všechno, co leží na disku: necommitnuté, nesledované i ignorované soubory taky.
# shellcheck disable=SC2086
if [ -n "$(git status --porcelain --ignored -- $DIRS)" ]; then
	echo "V šabloně nebo pluginu jsou změny mimo git, nejdřív je commitni nebo smaž:" >&2
	# shellcheck disable=SC2086
	git status --short --ignored -- $DIRS >&2
	exit 1
fi

echo "Nahraju wp-content/themes/pneukarnik a wp-content/plugins/pneukarnik-booking"
echo "na OSTRÝ WEB $FTP_USER@$HOST:$PORT$REMOTE z $(git rev-parse --short HEAD) (FTPS, v těch dvou adresářích"
echo "smaže soubory, které už lokálně nejsou; databáze a uploads beze změny)."
printf 'Pokračovat? [y/N] '
read -r odpoved
case "$odpoved" in
	y | Y) ;;
	*)
		echo "Zrušeno."
		exit 1
		;;
esac

# Heslo lftp samo vyžádá interaktivně (stdin zůstává volný, protože příkazy jdou přes -e, ne heredoc).
lftp -u "$FTP_USER" -p "$PORT" "ftp://$HOST" -e "
set ftp:ssl-force true;
set ftp:ssl-protect-data true;
# Certifikát hostingu (Webglobe) nesedí na vlastní doménu, přenos ale zůstává šifrovaný.
set ssl:verify-certificate false;
mirror --reverse --delete --verbose wp-content/themes/pneukarnik '$REMOTE/wp-content/themes/pneukarnik';
mirror --reverse --delete --verbose wp-content/plugins/pneukarnik-booking '$REMOTE/wp-content/plugins/pneukarnik-booking';
bye
"

echo "Hotovo ($(git rev-parse --short HEAD)). Zkontroluj na https://pneukarnik.cz, že nové věci fungují."
