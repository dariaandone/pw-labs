#!/usr/bin/env bash
# Pregatirea containerului pentru Laboratorul 8: Primul PHP
# Rulare: curl -fsSL https://raw.githubusercontent.com/dariaandone/pw-labs/main/setup/lab8.sh | bash
set -e

SITE="$HOME/site"
DATE="$HOME/date"

echo "==> 1/5 Instalez Nginx si PHP (dureaza un minut sau doua)"
sudo apt-get update -qq -o Acquire::Check-Date=false
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq nginx curl php-fpm php-cli php-mbstring > /dev/null
PHPV=$(php -r 'echo PHP_MAJOR_VERSION . "." . PHP_MINOR_VERSION;')

echo "==> 2/5 Pornesc PHP-FPM (php$PHPV-fpm)"
sudo service php$PHPV-fpm start > /dev/null || sudo service php$PHPV-fpm restart > /dev/null

echo "==> 3/5 Pregatesc folderul site-ului: $SITE"
if [ -d "$SITE" ]; then
    VECHI="$SITE-vechi-$(date +%H%M%S)"
    mv "$SITE" "$VECHI"
    echo "    Exista deja un site. L-am mutat in $VECHI"
fi
mkdir -p "$SITE"
cd "$SITE"
mkdir -p css imagini
cat > contact.html <<'SFARSIT_FISIER'
<!DOCTYPE html>
<html lang="ro">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Contact | Boabe</title>
    <link rel="stylesheet" href="css/stil.css">
</head>
<body>
    <header>
        <img src="imagini/logo.svg" alt="Boabe" width="64" height="64">
        <nav>
            <ul>
                <li><a href="index.html">Acasă</a></li>
                <li><a href="meniu.html">Meniu</a></li>
                <li><a href="contact.html" class="activ">Contact</a></li>
                <li><a href="rezervare.html">Rezervare</a></li>
            </ul>
        </nav>
    </header>

    <main>
        <h1>Contact</h1>

        <div class="doua-coloane">
            <section id="adresa">
                <h2>Unde ne găsiți</h2>
                <p>Strada Teilor nr. 12</p>
                <p>Telefon: <a href="tel:+40700000000">0700 000 000</a></p>
                <p>E-mail: <a href="mailto:salut@boabe.example">salut@boabe.example</a></p>
            </section>

            <section id="program">
                <h2>Program</h2>
                <ul>
                    <li>Luni - Vineri: 7:30 - 20:00</li>
                    <li>Sâmbătă - Duminică: 9:00 - 18:00</li>
                </ul>
            </section>
        </div>
    </main>

    <footer>
        <p>Strada Teilor nr. 12 · Luni - Vineri: 7:30 - 20:00 · Sâmbătă - Duminică: 9:00 - 18:00</p>
    </footer>
</body>
</html>
SFARSIT_FISIER
cat > index.html <<'SFARSIT_FISIER'
<!DOCTYPE html>
<html lang="ro">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Boabe, cafenea de cartier</title>
    <link rel="stylesheet" href="css/stil.css">
</head>
<body>
    <header>
        <img src="imagini/logo.svg" alt="Boabe" width="64" height="64">
        <nav>
            <ul>
                <li><a href="index.html" class="activ">Acasă</a></li>
                <li><a href="meniu.html">Meniu</a></li>
                <li><a href="contact.html">Contact</a></li>
                <li><a href="rezervare.html">Rezervare</a></li>
            </ul>
        </nav>
    </header>

    <main>
        <h1>Boabe, cafenea de cartier</h1>
        <p>Deschisă din 2019. Cafea prăjită de noi, deserturi făcute în casă.</p>

        <section id="despre">
            <h2>Despre noi</h2>
            <p>Prăjim cafeaua <strong>în fiecare marți</strong>, în cantități mici, ca să ajungă la voi proaspătă. Deserturile le face Ioana, în bucătăria din spate, după rețetele bunicii ei.</p>
            <p>La noi puteți lucra liniștiți: avem internet rapid, prize la fiecare masă și o terasă deschisă din aprilie până în octombrie.</p>
        </section>

        <section id="oferta">
            <h2>Oferta zilei</h2>
            <ul>
                <li>Espresso dublu <span class="pret">12 lei</span></li>
                <li>Cheesecake cu vișine <span class="pret">18 lei</span></li>
                <li>Limonadă cu mentă <span class="pret">14 lei</span></li>
            </ul>
            <p>Comandați oricare două și primiți <strong>10% reducere</strong>.</p>
        </section>

        <section id="preparare">
            <h2>Cum ne pregătim cafeaua</h2>
            <ol>
                <li>Alegem boabele de la ferme mici.</li>
                <li>Le prăjim marțea.</li>
                <li>Le măcinăm chiar înainte de preparare.</li>
            </ol>
        </section>

        <section id="galerie">
            <h2>Galerie</h2>
            <img src="imagini/cafea.svg" alt="Ceașcă de cappuccino cu o inimă desenată în spumă">
            <img src="imagini/desert.svg" alt="Felie de cheesecake cu vișine">
            <img src="imagini/terasa.svg" alt="Terasa cafenelei, cu mese și umbrele">
        </section>
    </main>

    <footer>
        <p>Strada Teilor nr. 12 · Luni - Vineri: 7:30 - 20:00 · Sâmbătă - Duminică: 9:00 - 18:00</p>
    </footer>
</body>
</html>
SFARSIT_FISIER
cat > meniu.html <<'SFARSIT_FISIER'
<!DOCTYPE html>
<html lang="ro">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Meniu | Boabe</title>
    <link rel="stylesheet" href="css/stil.css">
</head>
<body>
    <header>
        <img src="imagini/logo.svg" alt="Boabe" width="64" height="64">
        <nav>
            <ul>
                <li><a href="index.html">Acasă</a></li>
                <li><a href="meniu.html" class="activ">Meniu</a></li>
                <li><a href="contact.html">Contact</a></li>
                <li><a href="rezervare.html">Rezervare</a></li>
            </ul>
        </nav>
    </header>

    <main>
        <h1>Meniu</h1>

        <table>
            <caption>Cafea</caption>
            <thead>
                <tr>
                    <th>Produs</th>
                    <th>Mic</th>
                    <th>Mare</th>
                </tr>
            </thead>
            <tbody>
                <tr>
                    <td>Espresso</td>
                    <td>9 lei</td>
                    <td>12 lei</td>
                </tr>
                <tr>
                    <td>Cappuccino</td>
                    <td>12 lei</td>
                    <td>15 lei</td>
                </tr>
                <tr>
                    <td>Latte</td>
                    <td>13 lei</td>
                    <td>16 lei</td>
                </tr>
                <tr>
                    <td>Flat white</td>
                    <td>14 lei</td>
                    <td>-</td>
                </tr>
            </tbody>
        </table>

        <table>
            <caption>Deserturi</caption>
            <thead>
                <tr>
                    <th>Produs</th>
                    <th>Porție</th>
                </tr>
            </thead>
            <tbody>
                <tr>
                    <td>Cheesecake cu vișine</td>
                    <td>18 lei</td>
                </tr>
                <tr>
                    <td>Brioșă cu afine</td>
                    <td>11 lei</td>
                </tr>
                <tr>
                    <td>Tartă cu lămâie</td>
                    <td>16 lei</td>
                </tr>
            </tbody>
        </table>

        <p>Prețurile includ TVA.</p>
    </main>

    <footer>
        <p>Strada Teilor nr. 12 · Luni - Vineri: 7:30 - 20:00 · Sâmbătă - Duminică: 9:00 - 18:00</p>
    </footer>
</body>
</html>
SFARSIT_FISIER
cat > multumim.html <<'SFARSIT_FISIER'
<!DOCTYPE html>
<html lang="ro">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Mulțumim | Boabe</title>
    <link rel="stylesheet" href="css/stil.css">
</head>
<body>
    <header>
        <img src="imagini/logo.svg" alt="Boabe" width="64" height="64">
        <nav>
            <ul>
                <li><a href="index.html">Acasă</a></li>
                <li><a href="meniu.html">Meniu</a></li>
                <li><a href="contact.html">Contact</a></li>
                <li><a href="rezervare.html">Rezervare</a></li>
            </ul>
        </nav>
    </header>

    <main>
        <h1>Mulțumim!</h1>
        <p>Am primit rezervarea. Vă așteptăm!</p>
        <p><a href="index.html">Înapoi la pagina principală</a></p>
    </main>

    <footer>
        <p>Strada Teilor nr. 12 · Luni - Vineri: 7:30 - 20:00 · Sâmbătă - Duminică: 9:00 - 18:00</p>
    </footer>
</body>
</html>
SFARSIT_FISIER
cat > rezervare.html <<'SFARSIT_FISIER'
<!DOCTYPE html>
<html lang="ro">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Rezervare | Boabe</title>
    <link rel="stylesheet" href="css/stil.css">
</head>
<body>
    <header>
        <img src="imagini/logo.svg" alt="Boabe" width="64" height="64">
        <nav>
            <ul>
                <li><a href="index.html">Acasă</a></li>
                <li><a href="meniu.html">Meniu</a></li>
                <li><a href="contact.html">Contact</a></li>
                <li><a href="rezervare.html" class="activ">Rezervare</a></li>
            </ul>
        </nav>
    </header>

    <main>
        <h1>Rezervați o masă</h1>
        <p>Completați formularul și vă păstrăm masa 15 minute după ora aleasă.</p>

        <form action="multumim.html" method="post">
            <p>
                <label for="nume">Nume</label>
                <input type="text" id="nume" name="nume" required>
            </p>
            <p>
                <label for="telefon">Telefon</label>
                <input type="tel" id="telefon" name="telefon" required
                       pattern="0[0-9]{9}" title="10 cifre, începând cu 0, de exemplu 0722123456">
            </p>
            <p>
                <label for="email">E-mail</label>
                <input type="email" id="email" name="email">
            </p>
            <p>
                <label for="data">Data</label>
                <input type="date" id="data" name="data" required>
            </p>
            <p>
                <label for="ora">Ora</label>
                <input type="time" id="ora" name="ora" required min="07:30" max="19:30">
            </p>
            <p>
                <label for="persoane">Număr de persoane</label>
                <input type="number" id="persoane" name="persoane" required min="1" max="10">
            </p>

            <fieldset>
                <legend>Unde doriți să stați?</legend>
                <label><input type="radio" name="zona" value="interior" checked> Înăuntru</label>
                <label><input type="radio" name="zona" value="terasa"> Pe terasă</label>
            </fieldset>

            <p>
                <label for="ocazie">Ocazie</label>
                <select id="ocazie" name="ocazie">
                    <option value="">Nicio ocazie anume</option>
                    <option value="aniversare">Aniversare</option>
                    <option value="afaceri">Întâlnire de afaceri</option>
                </select>
            </p>
            <p>
                <label for="mesaj">Mesaj</label>
                <textarea id="mesaj" name="mesaj" rows="4" maxlength="500"></textarea>
            </p>
            <p>
                <label><input type="checkbox" name="newsletter" value="da"> Vreau să primesc oferta săptămânii pe e-mail</label>
            </p>

            <button type="submit">Trimite rezervarea</button>
        </form>
    </main>

    <footer>
        <p>Strada Teilor nr. 12 · Luni - Vineri: 7:30 - 20:00 · Sâmbătă - Duminică: 9:00 - 18:00</p>
    </footer>
</body>
</html>
SFARSIT_FISIER
cat > css/stil.css <<'SFARSIT_FISIER'
/* Stilul site-ului Boabe */

* {
    box-sizing: border-box;
}

body {
    margin: 0;
    font-family: Arial, Helvetica, sans-serif;
    line-height: 1.6;
    color: #3b2a20;
    background-color: #fdf8f2;
}

h1,
h2 {
    font-family: Georgia, "Times New Roman", serif;
    color: #6b3e26;
}

a {
    color: #a0522d;
}

header,
footer {
    padding: 16px;
    background-color: #3b2a20;
    color: #fdf8f2;
}

header {
    display: flex;
    align-items: center;
    justify-content: space-between;
}

nav ul {
    display: flex;
    gap: 24px;
    margin: 0;
    padding: 0;
    list-style: none;
}

nav a {
    color: #fdf8f2;
    font-weight: bold;
    text-decoration: none;
}

nav a.activ {
    text-decoration: underline;
}

main {
    max-width: 800px;
    margin: 0 auto;
    padding: 16px;
}

#oferta ul {
    display: flex;
    flex-wrap: wrap;
    gap: 16px;
    padding: 0;
    list-style: none;
}

#oferta li {
    flex: 1 1 200px;
    padding: 12px;
    border: 1px solid #e0d2c3;
    border-radius: 8px;
    background-color: #ffffff;
}

.pret {
    color: #a0522d;
    font-weight: bold;
}

table {
    width: 100%;
    margin-bottom: 24px;
    border-collapse: collapse;
}

caption {
    font-weight: bold;
    text-align: left;
}

th,
td {
    padding: 8px;
    border-bottom: 1px solid #e0d2c3;
    text-align: left;
}

footer p {
    margin: 0;
    text-align: center;
}

/* Lab 6: grid */

img {
    max-width: 100%;
    height: auto;
}

#galerie {
    display: grid;
    grid-template-columns: repeat(3, 1fr);
    gap: 16px;
}

#galerie h2 {
    grid-column: 1 / -1;
}

.doua-coloane {
    display: grid;
    grid-template-columns: 1fr 1fr;
    gap: 24px;
}

/* Lab 6: ecrane mici */

@media (max-width: 600px) {
    header {
        flex-direction: column;
        gap: 12px;
    }

    #galerie,
    .doua-coloane {
        grid-template-columns: 1fr;
    }
}

/* Lab 7: formularul de rezervare */
form {
    display: grid;
    gap: 16px;
    max-width: 480px;
    accent-color: #6b3e26;
}
form p {
    margin: 0;
}
label {
    display: block;
    margin-bottom: 4px;
    font-weight: bold;
}
input,
select,
textarea {
    width: 100%;
    padding: 8px;
    border: 1px solid #c9b6a3;
    border-radius: 6px;
    font: inherit;
}
input[type="radio"],
input[type="checkbox"] {
    width: auto;
}
fieldset {
    border: 1px solid #e0d2c3;
    border-radius: 8px;
}
fieldset label {
    display: inline-block;
    margin-right: 16px;
    font-weight: normal;
}
button {
    justify-self: start;
    padding: 12px 24px;
    border: none;
    border-radius: 6px;
    background-color: #6b3e26;
    color: #fdf8f2;
    font: inherit;
    font-weight: bold;
    cursor: pointer;
    transition: background-color 0.2s;
}
button:hover {
    background-color: #3b2a20;
}
input:focus,
select:focus,
textarea:focus,
button:focus {
    outline: 3px solid #e8c39e;
    outline-offset: 2px;
}
input:user-invalid,
select:user-invalid,
textarea:user-invalid {
    border-color: #b00020;
}
SFARSIT_FISIER
cat > imagini/cafea.svg <<'SFARSIT_FISIER'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 300" width="400" height="300">
  <rect width="400" height="300" fill="#e8d5c0"/>
  <ellipse cx="200" cy="225" rx="130" ry="30" fill="#fdf8f2"/>
  <path d="M110 120 h180 v60 a90 70 0 0 1 -180 0 z" fill="#fdf8f2"/>
  <path d="M290 135 a30 30 0 0 1 0 50" fill="none" stroke="#fdf8f2" stroke-width="12"/>
  <ellipse cx="200" cy="120" rx="90" ry="18" fill="#a0522d"/>
  <path d="M200 108 q-25 6 0 22 q25 -16 0 -22" fill="#fdf8f2"/>
</svg>
SFARSIT_FISIER
cat > imagini/desert.svg <<'SFARSIT_FISIER'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 300" width="400" height="300">
  <rect width="400" height="300" fill="#f3e3e6"/>
  <ellipse cx="200" cy="230" rx="150" ry="28" fill="#ffffff"/>
  <path d="M90 210 L300 210 L300 150 L90 120 z" fill="#f5e6c8"/>
  <path d="M90 120 L300 150 L300 135 L90 105 z" fill="#8b1e3f"/>
  <path d="M90 210 L300 210 L300 196 L90 196 z" fill="#c49a6c"/>
  <circle cx="150" cy="112" r="10" fill="#8b1e3f"/>
  <circle cx="200" cy="120" r="10" fill="#8b1e3f"/>
  <circle cx="250" cy="128" r="10" fill="#8b1e3f"/>
</svg>
SFARSIT_FISIER
cat > imagini/logo.svg <<'SFARSIT_FISIER'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="100" height="100">
  <circle cx="50" cy="50" r="48" fill="#6b3e26"/>
  <path d="M28 44 h38 v14 a19 19 0 0 1 -38 0 z" fill="#fdf8f2"/>
  <path d="M66 48 a8 8 0 0 1 0 14" fill="none" stroke="#fdf8f2" stroke-width="4"/>
  <path d="M38 36 q-4 -6 0 -12 M48 36 q-4 -6 0 -12 M58 36 q-4 -6 0 -12" fill="none" stroke="#fdf8f2" stroke-width="3" stroke-linecap="round"/>
</svg>
SFARSIT_FISIER
cat > imagini/terasa.svg <<'SFARSIT_FISIER'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 300" width="400" height="300">
  <rect width="400" height="300" fill="#cfe3ec"/>
  <rect y="220" width="400" height="80" fill="#c49a6c"/>
  <path d="M60 110 q60 -50 120 0 z" fill="#6b3e26"/>
  <rect x="117" y="110" width="6" height="110" fill="#3b2a20"/>
  <path d="M220 110 q60 -50 120 0 z" fill="#a0522d"/>
  <rect x="277" y="110" width="6" height="110" fill="#3b2a20"/>
  <rect x="85" y="200" width="70" height="8" fill="#3b2a20"/>
  <rect x="245" y="200" width="70" height="8" fill="#3b2a20"/>
</svg>
SFARSIT_FISIER

echo "==> 4/5 Configurez Nginx sa serveasca $SITE"
chmod o+x "$HOME"
sudo tee /etc/nginx/sites-available/default > /dev/null <<EOF
server {
    listen 80 default_server;
    listen [::]:80 default_server;

    root $SITE;
    index index.html;

    location / {
        try_files \$uri \$uri/ =404;
    }
}
EOF
sudo nginx -t
sudo service nginx restart > /dev/null

echo "==> 5/5 Verific"
COD=$(curl -s -o /dev/null -w "%{http_code}" http://localhost/)
if [ "$COD" = "200" ]; then
    echo "Gata! Serverul raspunde cu $COD."
    echo "Deschideti in browser: http://IP:PORT_SITE"
    echo "Fisierele site-ului sunt in: $SITE"
else
    echo "Serverul a raspuns cu $COD in loc de 200. Chemati profesorul."
    exit 1
fi
