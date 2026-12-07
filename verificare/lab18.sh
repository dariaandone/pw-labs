#!/usr/bin/env bash
# Verificarea Laboratorului 18: Utilizatori si autentificare
# Aduce containerul la finalul laboratorului (codul din wiki, deja scris) si testeaza ce trebuie sa faca.
# Rulare: curl -fsSL https://raw.githubusercontent.com/dariaandone/pw-labs/main/verificare/lab18.sh | bash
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

echo "==> Aduc containerul la finalul Laboratorului 18 (poate dura un minut)"
if ! curl -fsSL "$SETUP/lab19.sh" | bash > /tmp/verificare-pregatire.log 2>&1; then
    echo "Pregatirea a esuat. Detalii: cat /tmp/verificare-pregatire.log"
    exit 1
fi
cd ~
: > $HOME/.verificare-cj

echo "==> Testez Laboratorul 18"
verifica '18.1 Tabelul utilizatori are ioana si mihai, cu parola ca hash' '[ "$(sudo mysql -N cafenea -e "SELECT COUNT(*) FROM utilizatori WHERE parola_hash LIKE '\''\$2y\$%'\''")" = 2 ]'
verifica '18.2 Login ioana / Cafea-Ioana-2026: 302 spre panou' 'curl -s -i -d '\''utilizator=ioana&parola=Cafea-Ioana-2026'\'' localhost/admin/login.php | grep -q '\''^Location: rezervari.php'\'''
verifica '18.2 Acelasi mesaj pentru parola gresita si utilizator inexistent' 'A=$(curl -s -d '\''utilizator=ioana&parola=x'\'' localhost/admin/login.php | grep -o '\''Utilizator sau parolă greșită'\''); B=$(curl -s -d '\''utilizator=nimeni&parola=x'\'' localhost/admin/login.php | grep -o '\''Utilizator sau parolă greșită'\''); [ -n "$A" ] && [ "$A" = "$B" ]'
verifica '18.2 Parola veche cafea-buna nu mai merge' '! curl -s -i -d '\''parola=cafea-buna'\'' localhost/admin/login.php | grep -q '\''^Location:'\'''
verifica '18.3 P4: fara autentificare, 302 si nimic din pagina' 'R=$(curl -s -i localhost/admin/produs-nou.php); echo "$R" | grep -q '\''^Location: login.php'\'' && ! echo "$R" | grep -q '\''<form'\'''
verifica '18.3 Toate paginile din admin/ au paza (in afara de login si iesire)' '[ "$(grep -L doar-admin ~/site/admin/*.php | xargs -n1 basename | sort | tr '\''\n'\'' '\'' '\'')" = '\''iesire.php login.php '\'' ]'
verifica '18.3 Panoul arata cine e conectat' 'curl -s -c $HOME/.verificare-cj -b $HOME/.verificare-cj -d "utilizator=ioana&parola=Cafea-Ioana-2026" localhost/admin/login.php -o /dev/null && curl -s -b $HOME/.verificare-cj localhost/admin/produse.php | grep -q '\''Conectat ca <strong>ioana</strong>'\'''

rm -f "$HOME/.verificare-cj"
echo
echo "Rezultat: $BUNE teste trecute, $GRESITE gresite."
[ "$GRESITE" -eq 0 ] && echo "Codul din Laboratorul 18 functioneaza." || echo "Ceva nu merge: uitati-va la liniile [GRESIT]."
