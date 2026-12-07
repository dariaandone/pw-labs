#!/usr/bin/env bash
# Verificarea Laboratorului 21: Interactiuni in pagina
# Aduce containerul la finalul laboratorului (codul din wiki, deja scris) si testeaza ce trebuie sa faca.
# Rulare: curl -fsSL https://raw.githubusercontent.com/dariaandone/pw-labs/main/verificare/lab21.sh | bash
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

echo "==> Aduc containerul la finalul Laboratorului 21 (poate dura un minut)"
if ! curl -fsSL "$SETUP/lab22.sh" | bash > /tmp/verificare-pregatire.log 2>&1; then
    echo "Pregatirea a esuat. Detalii: cat /tmp/verificare-pregatire.log"
    exit 1
fi
cd ~
: > $HOME/.verificare-cj

echo "==> Testez Laboratorul 21"
verifica '21.1 Randurile din meniu au data-nume si data-pret' 'curl -s localhost/meniu.php | grep -q '\''data-nume="Espresso" data-pret="10.00"'\'''
verifica '21.1 Sectiunea Comanda mea exista si e ascunsa' 'curl -s localhost/meniu.php | grep -q '\''<section id="comanda" hidden>'\'''
verifica '21.1 Textul din date se pune cu textContent' 'grep -q '\''element.textContent = `${rand.dataset.nume}'\'' ~/site/js/site.js && ! grep -q '\''innerHTML'\'' ~/site/js/site.js'
verifica '21.2 Fereastra de confirmare, cu Renunta ca autofocus' 'curl -s -c $HOME/.verificare-cj -b $HOME/.verificare-cj -d "utilizator=ioana&parola=Cafea-Ioana-2026" localhost/admin/login.php -o /dev/null && curl -s -b $HOME/.verificare-cj localhost/admin/produse.php | grep -q '\''<dialog id="confirmare-stergere"'\'' && curl -s -b $HOME/.verificare-cj localhost/admin/produse.php | grep -q '\''id="renunta-stergere" class="secundar" autofocus'\'''
verifica '21.2 Fara alert si confirm' '! grep -q '\''confirm(\|alert('\'' ~/site/js/site.js'
verifica '21.3 Butonul de tema si localStorage' 'curl -s localhost/ | grep -q '\''id="buton-tema"'\'' && grep -q "localStorage.setItem('\''tema'\''" ~/site/js/site.js'
verifica '21.4 Filtrarea din meniu si mesajul pentru niciun rezultat' 'curl -s localhost/meniu.php | grep -q '\''id="niciun-rezultat" hidden'\'' && grep -q '\''function simplifica'\'' ~/site/js/site.js'

rm -f "$HOME/.verificare-cj"
echo
echo "Rezultat: $BUNE teste trecute, $GRESITE gresite."
[ "$GRESITE" -eq 0 ] && echo "Codul din Laboratorul 21 functioneaza." || echo "Ceva nu merge: uitati-va la liniile [GRESIT]."
