#!/usr/bin/env bash
# Verificarea Laboratorului 9: Prelucrarea formularelor in PHP
# Aduce containerul la finalul laboratorului (codul din wiki, deja scris) si testeaza ce trebuie sa faca.
# Rulare: curl -fsSL https://raw.githubusercontent.com/dariaandone/pw-labs/main/verificare/lab9.sh | bash
# ATENTIE: inlocuieste site-ul si baza de date din container (cele vechi sunt salvate in ~/site-vechi-..., ~/cafenea-vechi-....sql).

SETUP="${PW_SETUP:-https://raw.githubusercontent.com/dariaandone/pw-labs/main/setup}"
BUNE=0
GRESITE=0
ok()     { echo "  [OK]     $1"; BUNE=$((BUNE + 1)); }
gresit() { echo "  [GRESIT] $1"; GRESITE=$((GRESITE + 1)); }
verifica() {
    local descriere="$1"
    shift
    if bash -c "$1" > /dev/null 2>&1; then ok "$descriere"; else gresit "$descriere"; fi
}

echo "==> Aduc containerul la finalul Laboratorului 9 (poate dura un minut)"
if ! curl -fsSL "$SETUP/lab10.sh" | bash > /tmp/verificare-pregatire.log 2>&1; then
    echo "Pregatirea a esuat. Detalii: cat /tmp/verificare-pregatire.log"
    exit 1
fi
cd ~
: > $HOME/.verificare-cj

echo "==> Testez Laboratorul 9"
verifica '9.1 Cautarea gaseste Latte (capcana mb_stripos = 0 rezolvata)' 'curl -s '\''localhost/meniu.php?q=latte'\'' | grep -q '\''Latte'\'''
verifica '9.1 Cautarea dupa VISINE gaseste cheesecake-ul' 'curl -s '\''localhost/meniu.php?q=VI%C8%98INE'\'' | grep -qi '\''cheesecake'\'''
verifica '9.1 rezerva.php deschis direct trimite la formular (302)' 'curl -s -i localhost/rezerva.php | grep -q '\''^Location: rezervare.php'\'''
verifica '9.2 Textul cautat e afisat sigur (<b> devine &lt;b&gt;)' 'curl -s '\''localhost/meniu.php?q=%3Cb%3Ex%3C%2Fb%3E'\'' | grep -q '\''&lt;b&gt;x&lt;/b&gt;'\'''
verifica '9.3 Date gresite: raspuns 422' '[ "$(curl -s -o /dev/null -w '\''%{http_code}'\'' -d '\''nume=&telefon=abc&persoane=-5'\'' localhost/rezerva.php)" = 422 ]'
verifica '9.3 Telefonul abc0722123456xyz e refuzat (^ si $)' 'curl -s -d '\''nume=Ana&telefon=abc0722123456xyz'\'' localhost/rezerva.php | grep -qi '\''telefon'\'''
verifica '9.4 Rezervare corecta: 302 spre multumim.php (Post/Redirect/Get)' 'curl -s -i -d "nume=Test Verificare&telefon=0722000000&data=$(date -d tomorrow +%F)&ora=18:00&persoane=2&zona=terasa" localhost/rezerva.php | grep -q '\''^Location: multumim.php'\'''
verifica '9.4 Rezervarea a ajuns in ~/date/rezervari.csv' 'grep -q '\''Test Verificare'\'' ~/date/rezervari.csv'
verifica '9.4 Fisierul cu rezervari nu e in folderul site-ului' '[ ! -e ~/site/rezervari.csv ] && [ "$(curl -s -o /dev/null -w '\''%{http_code}'\'' localhost/rezervari.csv)" = 404 ]'

rm -f "$HOME/.verificare-cj"
echo
echo "Rezultat: $BUNE teste trecute, $GRESITE gresite."
[ "$GRESITE" -eq 0 ] && echo "Codul din Laboratorul 9 functioneaza." || echo "Ceva nu merge: uitati-va la liniile [GRESIT]."
