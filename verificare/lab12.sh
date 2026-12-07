#!/usr/bin/env bash
# Verificarea Laboratorului 12: Interogari
# Aduce containerul la finalul laboratorului (codul din wiki, deja scris) si testeaza ce trebuie sa faca.
# Rulare: curl -fsSL https://raw.githubusercontent.com/dariaandone/pw-labs/main/verificare/lab12.sh | bash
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

echo "==> Aduc containerul la finalul Laboratorului 12 (poate dura un minut)"
if ! curl -fsSL "$SETUP/lab13.sh" | bash > /tmp/verificare-pregatire.log 2>&1; then
    echo "Pregatirea a esuat. Detalii: cat /tmp/verificare-pregatire.log"
    exit 1
fi
cd ~
: > $HOME/.verificare-cj

echo "==> Testez Laboratorul 12"
verifica '12.1 Importul: 49 de rezervari' '[ "$(sudo mysql -N cafenea -e '\''SELECT COUNT(*) FROM rezervari'\'')" = 49 ]'
verifica '12.1 Campurile goale au devenit NULL (18 fara e-mail)' '[ "$(sudo mysql -N cafenea -e '\''SELECT COUNT(*) FROM rezervari WHERE email IS NULL'\'')" = 18 ]'
verifica '12.2 = NULL nu gaseste nimic' '[ "$(sudo mysql -N cafenea -e '\''SELECT COUNT(*) FROM rezervari WHERE email = NULL'\'')" = 0 ]'
verifica '12.2 AND/OR fara paranteze: 18, cu paranteze: 13' '[ "$(sudo mysql -N cafenea -e "SELECT COUNT(*) FROM rezervari WHERE zona = '\''terasa'\'' AND persoane >= 4 OR ocazie = '\''aniversare'\''")" = 18 ] && [ "$(sudo mysql -N cafenea -e "SELECT COUNT(*) FROM rezervari WHERE zona = '\''terasa'\'' AND (persoane >= 4 OR ocazie = '\''aniversare'\'')")" = 13 ]'
verifica '12.2 radulescu gaseste Radulescu cu diacritice' '[ "$(sudo mysql -N cafenea -e "SELECT COUNT(*) FROM rezervari WHERE nume LIKE '\''%radulescu%'\''")" = 1 ]'
verifica '12.4 GROUP BY cu o coloana in plus da 1055' 'sudo mysql cafenea -e '\''SELECT data, nume, COUNT(*) FROM rezervari GROUP BY data'\'' 2>&1 | grep -q 1055'
verifica '12.4 Maine: 5 rezervari' '[ "$(sudo mysql -N cafenea -e '\''SELECT COUNT(*) FROM rezervari WHERE data = CURDATE() + INTERVAL 1 DAY'\'')" = 5 ]'

rm -f "$HOME/.verificare-cj"
echo
echo "Rezultat: $BUNE teste trecute, $GRESITE gresite."
[ "$GRESITE" -eq 0 ] && echo "Codul din Laboratorul 12 functioneaza." || echo "Ceva nu merge: uitati-va la liniile [GRESIT]."
