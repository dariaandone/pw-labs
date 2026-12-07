#!/usr/bin/env bash
# Verificarea Laboratorului 10: Cookie-uri si sesiuni
# Aduce containerul la finalul laboratorului (codul din wiki, deja scris) si testeaza ce trebuie sa faca.
# Rulare: curl -fsSL https://raw.githubusercontent.com/dariaandone/pw-labs/main/verificare/lab10.sh | bash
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

echo "==> Aduc containerul la finalul Laboratorului 10 (poate dura un minut)"
if ! curl -fsSL "$SETUP/lab11.sh" | bash > /tmp/verificare-pregatire.log 2>&1; then
    echo "Pregatirea a esuat. Detalii: cat /tmp/verificare-pregatire.log"
    exit 1
fi
cd ~
: > $HOME/.verificare-cj

echo "==> Testez Laboratorul 10"
verifica '10.3 Panoul fara autentificare: 302 spre login.php' 'curl -s -i localhost/admin/rezervari.php | grep -q '\''^Location: login.php'\'''
verifica '10.3 ...si fara niciun rand din tabel dupa antete (exit)' '! curl -s localhost/admin/rezervari.php | grep -q '\''<td>'\'''
verifica '10.2 Cookie-ul admin=da nu deschide panoul' '! curl -s -b '\''admin=da'\'' localhost/admin/rezervari.php | grep -q '\''rezervări,'\'''
verifica '10.3 Parola gresita e refuzata' 'curl -s -d '\''parola=gresita'\'' localhost/admin/login.php | grep -q '\''Parolă greșită'\'''
verifica '10.3 Login cu cafea-buna: 302 spre panou' 'curl -s -i -c $HOME/.verificare-cj -d '\''parola=cafea-buna'\'' localhost/admin/login.php | grep -q '\''^Location: rezervari.php'\'''
verifica '10.3 Cookie-ul de sesiune are HttpOnly si SameSite' 'curl -s -i -d '\''parola=cafea-buna'\'' localhost/admin/login.php | grep -i '\''^Set-Cookie: PHPSESSID'\'' | grep -qi '\''HttpOnly'\'' && curl -s -i -d '\''parola=cafea-buna'\'' localhost/admin/login.php | grep -i '\''^Set-Cookie: PHPSESSID'\'' | grep -qi '\''SameSite=Lax'\'''
verifica '10.1 Panoul autentificat afiseaza rezervarile si totalul' 'curl -s -b $HOME/.verificare-cj localhost/admin/rezervari.php | grep -q '\''rezervări,'\'''
verifica '10.1 Rezervarea cu <script> apare ca text (e())' 'curl -s -b $HOME/.verificare-cj localhost/admin/rezervari.php | grep -q '\''&lt;script&gt;'\'''
verifica '10.1 Filtrul pe zi functioneaza' 'curl -s -b $HOME/.verificare-cj "localhost/admin/rezervari.php?zi=$(date -d tomorrow +%F)" | grep -q '\''rezervări,'\'''
verifica '10.2 Salutul din cookie e afisat sigur' 'curl -s -b '\''nume=<b>X</b>'\'' localhost/ | grep -q '\''Bună, &lt;b&gt;X'\'''

rm -f "$HOME/.verificare-cj"
echo
echo "Rezultat: $BUNE teste trecute, $GRESITE gresite."
[ "$GRESITE" -eq 0 ] && echo "Codul din Laboratorul 10 functioneaza." || echo "Ceva nu merge: uitati-va la liniile [GRESIT]."
