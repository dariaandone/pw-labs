#!/usr/bin/env bash
# Verificarea Laboratorului 22: fetch si JSON
# Aduce containerul la finalul laboratorului (codul din wiki, deja scris) si testeaza ce trebuie sa faca.
# Rulare: curl -fsSL https://raw.githubusercontent.com/dariaandone/pw-labs/main/verificare/lab22.sh | bash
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

echo "==> Aduc containerul la finalul Laboratorului 22 (poate dura un minut)"
if ! curl -fsSL "$SETUP/final.sh" | bash > /tmp/verificare-pregatire.log 2>&1; then
    echo "Pregatirea a esuat. Detalii: cat /tmp/verificare-pregatire.log"
    exit 1
fi
cd ~
: > $HOME/.verificare-cj

echo "==> Testez Laboratorul 22"
verifica '22.1 API-ul raspunde cu JSON' 'curl -s -i "localhost/api/ocupare.php?zi=$(date -d tomorrow +%F)" | grep -qi '\''^Content-Type: application/json'\'''
verifica '22.1 Locurile libere: interior 21 din 30, terasa 14 din 20 (maine)' 'curl -s "localhost/api/ocupare.php?zi=$(date -d tomorrow +%F)" | tr -d '\'' \n'\'' | grep -q '\''"interior":{"rezervate":9,"libere":21},"terasa":{"rezervate":6,"libere":14}'\'''
verifica '22.1 O zi gresita: 400, tot JSON' '[ "$(curl -s -o /dev/null -w '\''%{http_code}'\'' '\''localhost/api/ocupare.php?zi=abc'\'')" = 400 ] && curl -s '\''localhost/api/ocupare.php?zi=abc'\'' | grep -q '\''"eroare"'\'''
verifica '22.1 API-ul nu trimite nume sau telefoane' '! curl -s "localhost/api/ocupare.php?zi=$(date -d tomorrow +%F)" | grep -q '\''nume\|telefon'\'''
verifica '22.3 Codul verifica raspuns.ok si prinde erorile' 'grep -q '\''if (!raspuns.ok)'\'' ~/site/js/site.js && grep -q '\''Nu am putut verifica locurile libere'\'' ~/site/js/site.js'
verifica '22.4 Fara autentificare: 401 si JSON, nu redirectionare' 'R=$(curl -s -i -X POST -H '\''Content-Type: application/json'\'' -d '\''{"id":1,"disponibil":false}'\'' localhost/admin/disponibil.php); echo "$R" | grep -q '\''^HTTP/1.1 401'\'' && ! echo "$R" | grep -q '\''^Location'\'''
verifica '22.4 Cu autentificare: schimba disponibilitatea' 'curl -s -c $HOME/.verificare-cj -b $HOME/.verificare-cj -d "utilizator=ioana&parola=Cafea-Ioana-2026" localhost/admin/login.php -o /dev/null && curl -s -b $HOME/.verificare-cj -X POST -H '\''Content-Type: application/json'\'' -d '\''{"id":1,"disponibil":false}'\'' localhost/admin/disponibil.php | grep -q '\''"disponibil":false'\'' && [ "$(sudo mysql -N cafenea -e '\''SELECT disponibil FROM produse WHERE id = 1'\'')" = 0 ]; R=$?; sudo mysql cafenea -e '\''UPDATE produse SET disponibil = 1 WHERE id = 1'\''; exit $R'
verifica '22.4 Date gresite (id text): 422' 'curl -s -c $HOME/.verificare-cj -b $HOME/.verificare-cj -d "utilizator=ioana&parola=Cafea-Ioana-2026" localhost/admin/login.php -o /dev/null && [ "$(curl -s -o /dev/null -w '\''%{http_code}'\'' -b $HOME/.verificare-cj -X POST -H '\''Content-Type: application/json'\'' -d '\''{"id":"1 OR 1","disponibil":false}'\'' localhost/admin/disponibil.php)" = 422 ]'
verifica '22.4 GET e refuzat (405)' 'curl -s -c $HOME/.verificare-cj -b $HOME/.verificare-cj -d "utilizator=ioana&parola=Cafea-Ioana-2026" localhost/admin/login.php -o /dev/null && [ "$(curl -s -o /dev/null -w '\''%{http_code}'\'' -b $HOME/.verificare-cj localhost/admin/disponibil.php)" = 405 ]'

rm -f "$HOME/.verificare-cj"
echo
echo "Rezultat: $BUNE teste trecute, $GRESITE gresite."
[ "$GRESITE" -eq 0 ] && echo "Codul din Laboratorul 22 functioneaza." || echo "Ceva nu merge: uitati-va la liniile [GRESIT]."
