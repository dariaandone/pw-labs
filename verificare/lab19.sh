#!/usr/bin/env bash
# Verificarea Laboratorului 19: Primul JavaScript
# Aduce containerul la finalul laboratorului (codul din wiki, deja scris) si testeaza ce trebuie sa faca.
# Rulare: curl -fsSL https://raw.githubusercontent.com/dariaandone/pw-labs/main/verificare/lab19.sh | bash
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

echo "==> Aduc containerul la finalul Laboratorului 19 (poate dura un minut)"
if ! curl -fsSL "$SETUP/lab20.sh" | bash > /tmp/verificare-pregatire.log 2>&1; then
    echo "Pregatirea a esuat. Detalii: cat /tmp/verificare-pregatire.log"
    exit 1
fi
cd ~
: > $HOME/.verificare-cj

echo "==> Testez Laboratorul 19"
verifica '19.2 js/site.js e servit (200)' '[ "$(curl -s -o /dev/null -w '\''%{http_code}'\'' localhost/js/site.js)" = 200 ]'
verifica '19.2 site.js e legat cu defer, pe toate paginile' 'for p in / /meniu.php /contact.php /rezervare.php; do curl -s localhost$p | grep -q '\''<script src="/js/site.js" defer>'\'' || exit 1; done'
verifica '19.2 Codul pentru ziua de azi verifica programul' 'grep -q "querySelectorAll('\''#program li'\'')" ~/site/js/site.js'
verifica '19.3 Butonul Citeste mai mult e ascuns fara JavaScript (hidden)' 'curl -s localhost/ | grep -q '\''id="buton-despre".*hidden'\'''
verifica '19.3 Fara JavaScript, al doilea paragraf e vizibil' '! curl -s localhost/ | grep '\''id="despre-mai-mult"'\'' | grep -q hidden'
verifica '19.4 Butonul Meniu si clasa afisat (nu deschis)' 'curl -s localhost/ | grep -q '\''class="buton-meniu"'\'' && grep -q "toggle('\''afisat'\'')" ~/site/js/site.js && grep -q '\''#meniu-principal.afisat'\'' ~/site/css/stil.css'

rm -f "$HOME/.verificare-cj"
echo
echo "Rezultat: $BUNE teste trecute, $GRESITE gresite."
[ "$GRESITE" -eq 0 ] && echo "Codul din Laboratorul 19 functioneaza." || echo "Ceva nu merge: uitati-va la liniile [GRESIT]."
