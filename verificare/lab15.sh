#!/usr/bin/env bash
# Verificarea Laboratorului 15: PHP si MySQL
# Aduce containerul la finalul laboratorului (codul din wiki, deja scris) si testeaza ce trebuie sa faca.
# Rulare: curl -fsSL https://raw.githubusercontent.com/dariaandone/pw-labs/main/verificare/lab15.sh | bash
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

echo "==> Aduc containerul la finalul Laboratorului 15 (poate dura un minut)"
if ! curl -fsSL "$SETUP/lab16.sh" | bash > /tmp/verificare-pregatire.log 2>&1; then
    echo "Pregatirea a esuat. Detalii: cat /tmp/verificare-pregatire.log"
    exit 1
fi
cd ~
: > $HOME/.verificare-cj

echo "==> Testez Laboratorul 15"
verifica '15.1 PHP are PDO pentru MySQL' 'php -m | grep -q pdo_mysql'
verifica '15.2 Meniul vine din baza de date: 3 categorii' '[ "$(curl -s localhost/meniu.php | grep -c '\''<caption>'\'')" = 3 ]'
verifica '15.2 Pretul e afisat corect: Espresso 10 lei' 'curl -s localhost/meniu.php | grep -A1 '\''Espresso'\'' | grep -q '\''10 lei'\'''
verifica '15.3 Panoul afiseaza rezervarile din MySQL' 'curl -s -c $HOME/.verificare-cj -b $HOME/.verificare-cj -d "parola=cafea-buna" localhost/admin/login.php -o /dev/null && curl -s -b $HOME/.verificare-cj localhost/admin/rezervari.php | grep -q '\''rezervări,'\'''
verifica '15.4 parti/config.php e blocat (403)' '[ "$(curl -s -o /dev/null -w '\''%{http_code}'\'' localhost/parti/config.php)" = 403 ]'
verifica '15.4 MySQL oprit: meniul raspunde 503, pagina principala 200' 'sudo service mysql stop; A=$(curl -s -o /dev/null -w '\''%{http_code}'\'' localhost/meniu.php); B=$(curl -s -o /dev/null -w '\''%{http_code}'\'' localhost/); sudo service mysql start; sudo chmod 755 /var/run/mysqld; [ "$A" = 503 ] && [ "$B" = 200 ]'

rm -f "$HOME/.verificare-cj"
echo
echo "Rezultat: $BUNE teste trecute, $GRESITE gresite."
[ "$GRESITE" -eq 0 ] && echo "Codul din Laboratorul 15 functioneaza." || echo "Ceva nu merge: uitati-va la liniile [GRESIT]."
