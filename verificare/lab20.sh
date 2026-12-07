#!/usr/bin/env bash
# Verificarea Laboratorului 20: Validarea in timp ce scrieti
# Aduce containerul la finalul laboratorului (codul din wiki, deja scris) si testeaza ce trebuie sa faca.
# Rulare: curl -fsSL https://raw.githubusercontent.com/dariaandone/pw-labs/main/verificare/lab20.sh | bash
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

echo "==> Aduc containerul la finalul Laboratorului 20 (poate dura un minut)"
if ! curl -fsSL "$SETUP/lab21.sh" | bash > /tmp/verificare-pregatire.log 2>&1; then
    echo "Pregatirea a esuat. Detalii: cat /tmp/verificare-pregatire.log"
    exit 1
fi
cd ~
: > $HOME/.verificare-cj

echo "==> Testez Laboratorul 20"
verifica '20.1 Locul pentru contor, sub mesaj' 'curl -s localhost/rezervare.php | grep -q '\''id="contor-mesaj"'\'''
verifica '20.2 Sase locuri pentru erori in formularul de rezervare' '[ "$(curl -s localhost/rezervare.php | grep -c '\''class="eroare-camp" id="eroare-'\'')" = 6 ]'
verifica '20.2 Campurile sunt legate de mesaje (aria-describedby)' '[ "$(curl -s localhost/rezervare.php | grep -c '\''aria-describedby="eroare-'\'')" = 6 ]'
verifica '20.3 site.js are activeazaValidarea si regulile rezervarii' 'grep -q '\''function activeazaValidarea'\'' ~/site/js/site.js && grep -q "querySelector('\''#formular-rezervare'\'')" ~/site/js/site.js && grep -q '\''preventDefault'\'' ~/site/js/site.js'
verifica '20.3 Validarea pe server ramane (422 fara JavaScript)' '[ "$(curl -s -o /dev/null -w '\''%{http_code}'\'' -d '\''nume=&telefon=abc'\'' localhost/rezerva.php)" = 422 ]'
verifica '20.4 Formularul de produs: locuri de eroare mereu prezente' 'curl -s -c $HOME/.verificare-cj -b $HOME/.verificare-cj -d "utilizator=ioana&parola=Cafea-Ioana-2026" localhost/admin/login.php -o /dev/null && [ "$(curl -s -b $HOME/.verificare-cj localhost/admin/produs-nou.php | grep -c '\''class="eroare-camp" id="eroare-'\'')" = 5 ]'
verifica '20.4 Mesajul serverului apare in acelasi loc ca al JavaScript-ului' 'curl -s -c $HOME/.verificare-cj -b $HOME/.verificare-cj -d "utilizator=ioana&parola=Cafea-Ioana-2026" localhost/admin/login.php -o /dev/null && curl -s -b $HOME/.verificare-cj -d '\''nume=X&pret=abc&categorie_id=1'\'' localhost/admin/produs-nou.php | grep -q '\''id="eroare-pret">Scrieți un preț'\'''

rm -f "$HOME/.verificare-cj"
echo
echo "Rezultat: $BUNE teste trecute, $GRESITE gresite."
[ "$GRESITE" -eq 0 ] && echo "Codul din Laboratorul 20 functioneaza." || echo "Ceva nu merge: uitati-va la liniile [GRESIT]."
