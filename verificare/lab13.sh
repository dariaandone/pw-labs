#!/usr/bin/env bash
# Verificarea Laboratorului 13: Modificari si tabele legate
# Aduce containerul la finalul laboratorului (codul din wiki, deja scris) si testeaza ce trebuie sa faca.
# Rulare: curl -fsSL https://raw.githubusercontent.com/dariaandone/pw-labs/main/verificare/lab13.sh | bash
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

echo "==> Aduc containerul la finalul Laboratorului 13 (poate dura un minut)"
if ! curl -fsSL "$SETUP/lab14.sh" | bash > /tmp/verificare-pregatire.log 2>&1; then
    echo "Pregatirea a esuat. Detalii: cat /tmp/verificare-pregatire.log"
    exit 1
fi
cd ~
: > $HOME/.verificare-cj

echo "==> Testez Laboratorul 13"
verifica '13.1 Espresso costa 10 lei' '[ "$(sudo mysql -N cafenea -e '\''SELECT pret FROM produse WHERE id = 1'\'')" = 10.00 ]'
verifica '13.1 Rezervarea lui Radu Marin a fost stearsa' '[ "$(sudo mysql -N cafenea -e "SELECT COUNT(*) FROM rezervari WHERE nume = '\''Radu Marin'\''")" = 0 ]'
verifica '13.1 ROLLBACK anuleaza un UPDATE fara WHERE' 'sudo mysql cafenea -e '\''START TRANSACTION; UPDATE produse SET pret = 0; ROLLBACK;'\'' && [ "$(sudo mysql -N cafenea -e '\''SELECT COUNT(*) FROM produse WHERE pret = 0'\'')" = 0 ]'
verifica '13.2 Categoria cafea (litera mica) e refuzata (1062)' 'sudo mysql cafenea -e "INSERT INTO categorii (nume) VALUES ('\''cafea'\'')" 2>&1 | grep -q 1062'
verifica '13.2 O categorie inexistenta e refuzata (1452)' 'sudo mysql cafenea -e '\''UPDATE produse SET categorie_id = 99 WHERE id = 1'\'' 2>&1 | grep -q 1452'
verifica '13.3 JOIN: toate cele 9 produse au categorie' '[ "$(sudo mysql -N cafenea -e '\''SELECT COUNT(*) FROM produse p JOIN categorii c ON c.id = p.categorie_id'\'')" = 9 ]'
verifica '13.4 Stergerea unei categorii cu produse e refuzata (RESTRICT, 1451)' 'sudo mysql cafenea -e "DELETE FROM categorii WHERE nume = '\''Deserturi'\''" 2>&1 | grep -q 1451'

rm -f "$HOME/.verificare-cj"
echo
echo "Rezultat: $BUNE teste trecute, $GRESITE gresite."
[ "$GRESITE" -eq 0 ] && echo "Codul din Laboratorul 13 functioneaza." || echo "Ceva nu merge: uitati-va la liniile [GRESIT]."
