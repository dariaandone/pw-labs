#!/usr/bin/env bash
# Verificarea Laboratorului 17: Adaugare, modificare, stergere
# Aduce containerul la finalul laboratorului (codul din wiki, deja scris) si testeaza ce trebuie sa faca.
# Rulare: curl -fsSL https://raw.githubusercontent.com/dariaandone/pw-labs/main/verificare/lab17.sh | bash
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

echo "==> Aduc containerul la finalul Laboratorului 17 (poate dura un minut)"
if ! curl -fsSL "$SETUP/lab18.sh" | bash > /tmp/verificare-pregatire.log 2>&1; then
    echo "Pregatirea a esuat. Detalii: cat /tmp/verificare-pregatire.log"
    exit 1
fi
cd ~
: > $HOME/.verificare-cj

echo "==> Testez Laboratorul 17"
verifica '17.1 Lista produselor din panou' 'curl -s -c $HOME/.verificare-cj -b $HOME/.verificare-cj -d "parola=cafea-buna" localhost/admin/login.php -o /dev/null && curl -s -b $HOME/.verificare-cj localhost/admin/produse.php | grep -q '\''Adaugă un produs'\'''
verifica '17.2 Date gresite: 422 si patru mesaje sub campuri' 'curl -s -c $HOME/.verificare-cj -b $HOME/.verificare-cj -d "parola=cafea-buna" localhost/admin/login.php -o /dev/null && R=$(curl -s -i -b $HOME/.verificare-cj -d '\''nume=&pret=abc&pret_mare=x&categorie_id=99'\'' localhost/admin/produs-nou.php) && echo "$R" | grep -q '\''^HTTP/1.1 422'\'' && [ "$(echo "$R" | grep -c '\''eroare-camp'\'')" -ge 4 ]'
verifica '17.2 Valoarea cu ghilimele ramane intreaga in formular (e() in value)' 'curl -s -c $HOME/.verificare-cj -b $HOME/.verificare-cj -d "parola=cafea-buna" localhost/admin/login.php -o /dev/null && curl -s -b $HOME/.verificare-cj --data-urlencode '\''nume=Cafea "speciala"'\'' -d '\''pret=abc&categorie_id=1'\'' localhost/admin/produs-nou.php | grep -q '\''value="Cafea &quot;speciala&quot;"'\'''
verifica '17.2 Adaugarea: 302, mesajul apare o singura data' 'curl -s -c $HOME/.verificare-cj -b $HOME/.verificare-cj -d "parola=cafea-buna" localhost/admin/login.php -o /dev/null && curl -s -i -b $HOME/.verificare-cj -c $HOME/.verificare-cj -d '\''nume=Produs Verificare&pret=14&pret_mare=17,50&categorie_id=1&disponibil=1'\'' localhost/admin/produs-nou.php | grep -q '\''^Location: produse.php'\'' && curl -s -b $HOME/.verificare-cj -c $HOME/.verificare-cj localhost/admin/produse.php | grep -q '\''class="succes"'\'' && ! curl -s -b $HOME/.verificare-cj -c $HOME/.verificare-cj localhost/admin/produse.php | grep -q '\''class="succes"'\'''
verifica '17.2 Pretul 17,50 a fost salvat ca 17.50' '[ "$(sudo mysql -N cafenea -e "SELECT pret_mare FROM produse WHERE nume = '\''Produs Verificare'\''")" = 17.50 ]'
verifica '17.3 Modificarea schimba doar produsul ales' 'curl -s -c $HOME/.verificare-cj -b $HOME/.verificare-cj -d "parola=cafea-buna" localhost/admin/login.php -o /dev/null && ID=$(sudo mysql -N cafenea -e "SELECT id FROM produse WHERE nume = '\''Produs Verificare'\''") && curl -s -b $HOME/.verificare-cj -c $HOME/.verificare-cj -o /dev/null -d '\''nume=Produs Modificat&pret=15&pret_mare=&categorie_id=1'\'' "localhost/admin/produs-modifica.php?id=$ID" && [ "$(sudo mysql -N cafenea -e "SELECT COUNT(*) FROM produse WHERE nume = '\''Produs Modificat'\'' AND pret_mare IS NULL AND disponibil = 0")" = 1 ] && [ "$(sudo mysql -N cafenea -e "SELECT nume FROM produse WHERE id = 1")" = Espresso ]'
verifica '17.3 Produs inexistent: 404' 'curl -s -c $HOME/.verificare-cj -b $HOME/.verificare-cj -d "parola=cafea-buna" localhost/admin/login.php -o /dev/null && [ "$(curl -s -o /dev/null -w '\''%{http_code}'\'' -b $HOME/.verificare-cj '\''localhost/admin/produs-modifica.php?id=999'\'')" = 404 ]'
verifica '17.4 Stergerea prin GET e refuzata (405)' 'curl -s -c $HOME/.verificare-cj -b $HOME/.verificare-cj -d "parola=cafea-buna" localhost/admin/login.php -o /dev/null && [ "$(curl -s -o /dev/null -w '\''%{http_code}'\'' -b $HOME/.verificare-cj '\''localhost/admin/produs-sterge.php?id=1'\'')" = 405 ]'
verifica '17.4 Stergerea prin POST: 302 si produsul dispare' 'curl -s -c $HOME/.verificare-cj -b $HOME/.verificare-cj -d "parola=cafea-buna" localhost/admin/login.php -o /dev/null && ID=$(sudo mysql -N cafenea -e "SELECT id FROM produse WHERE nume = '\''Produs Modificat'\''") && curl -s -i -b $HOME/.verificare-cj -c $HOME/.verificare-cj -d "id=$ID" localhost/admin/produs-sterge.php | grep -q '\''^Location: produse.php'\'' && [ "$(sudo mysql -N cafenea -e "SELECT COUNT(*) FROM produse WHERE nume = '\''Produs Modificat'\''")" = 0 ]'

rm -f "$HOME/.verificare-cj"
echo
echo "Rezultat: $BUNE teste trecute, $GRESITE gresite."
[ "$GRESITE" -eq 0 ] && echo "Codul din Laboratorul 17 functioneaza." || echo "Ceva nu merge: uitati-va la liniile [GRESIT]."
