#!/usr/bin/env bash
# Verificarea Laboratorului 14: Indexuri, utilizatori si copii de siguranta
# Aduce containerul la finalul laboratorului (codul din wiki, deja scris) si testeaza ce trebuie sa faca.
# Rulare: curl -fsSL https://raw.githubusercontent.com/dariaandone/pw-labs/main/verificare/lab14.sh | bash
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

echo "==> Aduc containerul la finalul Laboratorului 14 (poate dura un minut)"
if ! curl -fsSL "$SETUP/lab15.sh" | bash > /tmp/verificare-pregatire.log 2>&1; then
    echo "Pregatirea a esuat. Detalii: cat /tmp/verificare-pregatire.log"
    exit 1
fi
cd ~
: > $HOME/.verificare-cj

echo "==> Testez Laboratorul 14"
verifica '14.1 Indexul idx_data exista si e folosit' 'sudo mysql cafenea -e '\''EXPLAIN SELECT nume FROM rezervari WHERE data = CURDATE()\G'\'' | grep -q '\''key: idx_data'\'''
verifica '14.3 boabe_app se conecteaza cu parola' 'mysql -u boabe_app -pCafea-Buna-2026 cafenea -e '\''SELECT COUNT(*) FROM produse'\'''
verifica '14.3 boabe_app are doar SELECT, INSERT, UPDATE, DELETE pe cafenea' 'sudo mysql -N -e "SHOW GRANTS FOR '\''boabe_app'\''@'\''localhost'\''" | grep -q '\''SELECT, INSERT, UPDATE, DELETE ON `cafenea`'\'''
verifica '14.3 boabe_app nu poate sterge tabele (1142)' 'mysql -u boabe_app -pCafea-Buna-2026 cafenea -e '\''DROP TABLE produse'\'' 2>&1 | grep -q 1142'
verifica '14.4 mysqldump si refacerea pastreaza toate rezervarile' 'sudo mysqldump cafenea > /tmp/verif.sql && sudo mysql -e '\''CREATE DATABASE verif_test'\'' && sudo mysql verif_test < /tmp/verif.sql && [ "$(sudo mysql -N -e '\''SELECT COUNT(*) FROM verif_test.rezervari'\'')" = "$(sudo mysql -N -e '\''SELECT COUNT(*) FROM cafenea.rezervari'\'')" ]; R=$?; sudo mysql -e '\''DROP DATABASE IF EXISTS verif_test'\''; rm -f /tmp/verif.sql; exit $R'

rm -f "$HOME/.verificare-cj"
echo
echo "Rezultat: $BUNE teste trecute, $GRESITE gresite."
[ "$GRESITE" -eq 0 ] && echo "Codul din Laboratorul 14 functioneaza." || echo "Ceva nu merge: uitati-va la liniile [GRESIT]."
