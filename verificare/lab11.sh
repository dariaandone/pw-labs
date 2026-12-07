#!/usr/bin/env bash
# Verificarea Laboratorului 11: Primul tabel in MySQL
# Aduce containerul la finalul laboratorului (codul din wiki, deja scris) si testeaza ce trebuie sa faca.
# Rulare: curl -fsSL https://raw.githubusercontent.com/dariaandone/pw-labs/main/verificare/lab11.sh | bash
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

echo "==> Aduc containerul la finalul Laboratorului 11 (poate dura un minut)"
if ! curl -fsSL "$SETUP/lab12.sh" | bash > /tmp/verificare-pregatire.log 2>&1; then
    echo "Pregatirea a esuat. Detalii: cat /tmp/verificare-pregatire.log"
    exit 1
fi
cd ~
: > $HOME/.verificare-cj

echo "==> Testez Laboratorul 11"
verifica '11.1 Serverul MySQL ruleaza' 'sudo mysqladmin ping'
verifica '11.1 mysql -u root fara sudo e refuzat (1698)' 'mysql -u root -e '\''SELECT 1'\'' 2>&1 | grep -q 1698'
verifica '11.2 Tabelul produse are 8 produse' '[ "$(sudo mysql -N cafenea -e '\''SELECT COUNT(*) FROM produse'\'')" = 8 ]'
verifica '11.2 pret e DECIMAL(6,2), pret_mare poate fi NULL' 'sudo mysql -N cafenea -e "SELECT COLUMN_TYPE, IS_NULLABLE FROM information_schema.COLUMNS WHERE TABLE_NAME='\''produse'\'' AND COLUMN_NAME IN ('\''pret'\'','\''pret_mare'\'')" | tr '\''\n'\'' '\'' '\'' | grep -q '\''decimal(6,2).NO decimal(6,2).YES'\'''
verifica '11.3 telefon e CHAR(10), zona e ENUM' 'sudo mysql -N cafenea -e "SELECT GROUP_CONCAT(COLUMN_TYPE) FROM information_schema.COLUMNS WHERE TABLE_NAME='\''rezervari'\'' AND COLUMN_NAME IN ('\''telefon'\'','\''zona'\'')" | grep -q "char(10)"'
verifica '11.4 Doua rezervari scrise de mana' '[ "$(sudo mysql -N cafenea -e '\''SELECT COUNT(*) FROM rezervari'\'')" = 2 ]'
verifica '11.4 Diacriticele au ajuns intregi' '[ "$(sudo mysql -N cafenea -e "SELECT COUNT(*) FROM produse WHERE nume = '\''Cheesecake cu vișine'\'' AND CHAR_LENGTH(nume) = 20")" = 1 ]'
verifica '11.4 Zona gradina e refuzata' 'sudo mysql cafenea -e "INSERT INTO rezervari (data, ora, persoane, zona, nume, telefon) VALUES ('\''2027-02-14'\'','\''12:00'\'',2,'\''gradina'\'','\''X'\'','\''0700000000'\'')" 2>&1 | grep -q 1265'

rm -f "$HOME/.verificare-cj"
echo
echo "Rezultat: $BUNE teste trecute, $GRESITE gresite."
[ "$GRESITE" -eq 0 ] && echo "Codul din Laboratorul 11 functioneaza." || echo "Ceva nu merge: uitati-va la liniile [GRESIT]."
