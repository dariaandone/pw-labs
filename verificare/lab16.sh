#!/usr/bin/env bash
# Verificarea Laboratorului 16: Datele vizitatorilor in SQL
# Aduce containerul la finalul laboratorului (codul din wiki, deja scris) si testeaza ce trebuie sa faca.
# Rulare: curl -fsSL https://raw.githubusercontent.com/dariaandone/pw-labs/main/verificare/lab16.sh | bash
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

echo "==> Aduc containerul la finalul Laboratorului 16 (poate dura un minut)"
if ! curl -fsSL "$SETUP/lab17.sh" | bash > /tmp/verificare-pregatire.log 2>&1; then
    echo "Pregatirea a esuat. Detalii: cat /tmp/verificare-pregatire.log"
    exit 1
fi
cd ~
: > $HOME/.verificare-cj

echo "==> Testez Laboratorul 16"
verifica '16.1 Atacul OR 1=1 nu mai afiseaza toate rezervarile' 'curl -s -c $HOME/.verificare-cj -b $HOME/.verificare-cj -d "parola=cafea-buna" localhost/admin/login.php -o /dev/null && ! curl -s -G -b $HOME/.verificare-cj --data-urlencode "zi=2000-01-01'\'' OR '\''1'\''='\''1" localhost/admin/rezervari.php | grep -q '\''48 rezervări'\'''
verifica '16.1 Atacul cu UPDATE nu schimba produsele' 'curl -s -c $HOME/.verificare-cj -b $HOME/.verificare-cj -d "parola=cafea-buna" localhost/admin/login.php -o /dev/null && curl -s -G -b $HOME/.verificare-cj --data-urlencode "zi=2000-01-01'\''; UPDATE produse SET nume = '\''Spart'\'' WHERE id = 1; -- x" localhost/admin/rezervari.php -o /dev/null && [ "$(sudo mysql -N cafenea -e '\''SELECT nume FROM produse WHERE id = 1'\'')" = Espresso ]'
verifica '16.1 O zi gresita (abc) nu da eroare' 'curl -s -c $HOME/.verificare-cj -b $HOME/.verificare-cj -d "parola=cafea-buna" localhost/admin/login.php -o /dev/null && [ "$(curl -s -o /dev/null -w '\''%{http_code}'\'' -b $HOME/.verificare-cj '\''localhost/admin/rezervari.php?zi=abc'\'')" = 200 ]'
verifica '16.2 Cautarea BRIOSA gaseste Briosa cu afine' 'curl -s '\''localhost/meniu.php?q=BRIOSA'\'' | grep -q '\''Brioșă cu afine'\'''
verifica '16.2 Filtrul pe categorie: q=cu si Deserturi dau 3 produse' '[ "$(curl -s '\''localhost/meniu.php?q=cu&categorie=2'\'' | grep -c '\''produs.php?id='\'')" = 3 ]'
verifica '16.3 produs.php?id=1 are descrierea' 'curl -s '\''localhost/produs.php?id=1'\'' | grep -q '\''shot dublu'\'''
verifica '16.3 id inexistent sau gresit: 404' 'for i in 999 abc '\''1%20OR%201=1'\''; do [ "$(curl -s -o /dev/null -w '\''%{http_code}'\'' "localhost/produs.php?id=$i")" = 404 ] || exit 1; done'
verifica '16.3 Titlul paginii trece prin e()' 'grep -q '\''<title><?= e($titlu) ?></title>'\'' ~/site/parti/antet.php'
verifica '16.4 Rezervarea din formular ajunge in MySQL, cu apostrof' 'curl -s -o /dev/null -d "nume=Ana O'\''Verificare&telefon=0722999888&data=$(date -d tomorrow +%F)&ora=18:00&persoane=2&zona=terasa" localhost/rezerva.php && [ "$(sudo mysql -N cafenea -e "SELECT COUNT(*) FROM rezervari WHERE nume = '\''Ana O'\'''\''Verificare'\''")" = 1 ]'
verifica '16.4 creata_la are ora Romaniei (SET time_zone)' '[ "$(sudo mysql -N cafenea -e "SELECT ABS(TIMESTAMPDIFF(MINUTE, creata_la, CONVERT_TZ(UTC_TIMESTAMP(), '\''+00:00'\'', '\''$(TZ=Europe/Bucharest date +%:z)'\''))) < 5 FROM rezervari WHERE telefon = '\''0722999888'\''")" = 1 ]; R=$?; sudo mysql cafenea -e "DELETE FROM rezervari WHERE telefon = '\''0722999888'\''"; exit $R'

rm -f "$HOME/.verificare-cj"
echo
echo "Rezultat: $BUNE teste trecute, $GRESITE gresite."
[ "$GRESITE" -eq 0 ] && echo "Codul din Laboratorul 16 functioneaza." || echo "Ceva nu merge: uitati-va la liniile [GRESIT]."
