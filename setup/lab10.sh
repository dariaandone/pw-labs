#!/usr/bin/env bash
# Pregatirea containerului pentru Laboratorul 10: Cookie-uri si sesiuni
# Rulare: curl -fsSL https://raw.githubusercontent.com/dariaandone/pw-labs/main/setup/lab10.sh | bash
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
mkdir -p css imagini parti
cat > contact.php <<'SFARSIT_FISIER'
<?php
require 'parti/functii.php';
$titlu = 'Contact | Boabe';
$pagina = 'contact.php';
require 'parti/antet.php';
?>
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

<?php require 'parti/subsol.php'; ?>
SFARSIT_FISIER
cat > index.php <<'SFARSIT_FISIER'
<?php
require 'parti/functii.php';
$titlu = 'Boabe, cafenea de cartier';
$pagina = 'index.php';
require 'parti/antet.php';
?>
    <main>
        <h1>Boabe, cafenea de cartier</h1>
        <p>Deschisă din 2019. Cafea prăjită de noi, deserturi făcute în casă.</p>

<?php
if (esteDeschis()) {
    echo '<p class="stare deschis">Acum suntem deschiși</p>';
} else {
    echo '<p class="stare inchis">Acum suntem închiși</p>';
}
?>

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

<?php require 'parti/subsol.php'; ?>
SFARSIT_FISIER
cat > meniu.php <<'SFARSIT_FISIER'
<?php
require 'parti/functii.php';

$cafea = [
    ['nume' => 'Espresso',   'mic' => 9,  'mare' => 12],
    ['nume' => 'Cappuccino', 'mic' => 12, 'mare' => 15],
    ['nume' => 'Latte',      'mic' => 13, 'mare' => 16],
    ['nume' => 'Flat white', 'mic' => 14, 'mare' => null],
];

$deserturi = [
    ['nume' => 'Cheesecake cu vișine', 'pret' => 18],
    ['nume' => 'Brioșă cu afine',      'pret' => 11],
    ['nume' => 'Tartă cu lămâie',      'pret' => 16],
];

$q = trim($_GET['q'] ?? '');
if ($q !== '') {
    $cafea = cauta($cafea, $q);
    $deserturi = cauta($deserturi, $q);
}

$titlu = 'Meniu | Boabe';
$pagina = 'meniu.php';
require 'parti/antet.php';
?>
    <main>
        <h1>Meniu</h1>

        <form action="meniu.php" method="get" role="search">
            <p>
                <label for="q">Caută în meniu</label>
                <input type="search" id="q" name="q" value="<?= e($q) ?>">
            </p>
            <button type="submit">Caută</button>
        </form>

<?php if ($q !== ''): ?>
        <p>Rezultate pentru: <strong><?= e($q) ?></strong>. <a href="meniu.php">Tot meniul</a></p>
<?php endif; ?>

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
<?php foreach ($cafea as $produs): ?>
                <tr>
                    <td><?= $produs['nume'] ?></td>
                    <td><?= pret($produs['mic']) ?></td>
                    <td><?= pret($produs['mare']) ?></td>
                </tr>
<?php endforeach; ?>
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
<?php foreach ($deserturi as $produs): ?>
                <tr>
                    <td><?= $produs['nume'] ?></td>
                    <td><?= pret($produs['pret']) ?></td>
                </tr>
<?php endforeach; ?>
            </tbody>
        </table>

        <p>Prețurile includ TVA.</p>
    </main>

<?php require 'parti/subsol.php'; ?>
SFARSIT_FISIER
cat > multumim.php <<'SFARSIT_FISIER'
<?php
require 'parti/functii.php';
$titlu = 'Mulțumim | Boabe';
$pagina = '';
require 'parti/antet.php';
?>
    <main>
        <h1>Mulțumim!</h1>
        <p>Am primit rezervarea. Vă așteptăm!</p>
        <p><a href="index.php">Înapoi la pagina principală</a></p>
    </main>

<?php require 'parti/subsol.php'; ?>
SFARSIT_FISIER
cat > rezerva.php <<'SFARSIT_FISIER'
<?php
// Primește formularul de rezervare: verifică datele, le salvează, trimite la pagina de mulțumire
require 'parti/functii.php';

// Aici se ajunge doar prin trimiterea formularului
if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    header('Location: rezervare.php');
    exit;
}

// 1. Citim datele. Dacă un câmp lipsește, ?? pune în loc un text gol.
$nume     = trim($_POST['nume'] ?? '');
$telefon  = trim($_POST['telefon'] ?? '');
$email    = trim($_POST['email'] ?? '');
$data     = $_POST['data'] ?? '';
$ora      = $_POST['ora'] ?? '';
$persoane = $_POST['persoane'] ?? '';
$zona     = $_POST['zona'] ?? '';
$ocazie   = $_POST['ocazie'] ?? '';
$mesaj    = trim($_POST['mesaj'] ?? '');
$newsletter = isset($_POST['newsletter']) ? 'da' : 'nu';

// 2. Verificăm fiecare câmp, cu aceleași reguli ca în formular
$erori = [];

if ($nume === '' || mb_strlen($nume) > 100) {
    $erori[] = 'Scrieți numele (cel mult 100 de caractere).';
}
if (!preg_match('/^0[0-9]{9}$/', $telefon)) {
    $erori[] = 'Telefonul trebuie să aibă 10 cifre și să înceapă cu 0.';
}
if ($email !== '' && !filter_var($email, FILTER_VALIDATE_EMAIL)) {
    $erori[] = 'Adresa de e-mail nu este validă.';
}
if (!preg_match('/^[0-9]{4}-[0-9]{2}-[0-9]{2}$/', $data) || $data < date('Y-m-d')) {
    $erori[] = 'Alegeți o dată de azi încolo.';
}
if (!preg_match('/^[0-9]{2}:[0-9]{2}$/', $ora) || $ora < '07:30' || $ora > '19:30') {
    $erori[] = 'Alegeți o oră între 07:30 și 19:30.';
}
if (!ctype_digit($persoane) || $persoane < 1 || $persoane > 10) {
    $erori[] = 'Numărul de persoane trebuie să fie între 1 și 10.';
}
if (!in_array($zona, ['interior', 'terasa'])) {
    $erori[] = 'Alegeți înăuntru sau pe terasă.';
}
if (!in_array($ocazie, ['', 'aniversare', 'afaceri'])) {
    $erori[] = 'Ocazia aleasă nu există.';
}
if (mb_strlen($mesaj) > 500) {
    $erori[] = 'Mesajul poate avea cel mult 500 de caractere.';
}

// 3. Date greșite: afișăm erorile și ne oprim
if (count($erori) > 0) {
    http_response_code(422);
    $titlu = 'Rezervare | Boabe';
    $pagina = 'rezervare.php';
    require 'parti/antet.php';
    ?>
    <main>
        <h1>Rezervarea nu a fost trimisă</h1>
        <ul class="erori">
<?php foreach ($erori as $eroare): ?>
            <li><?= e($eroare) ?></li>
<?php endforeach; ?>
        </ul>
        <p>Apăsați butonul <strong>Înapoi</strong> al browserului și corectați.</p>
    </main>
    <?php
    require 'parti/subsol.php';
    exit;
}

// 4. Datele sunt bune: adăugăm un rând la sfârșitul fișierului
$rand = [date('Y-m-d H:i:s'), $data, $ora, $persoane, $zona, $nume, $telefon, $email, $ocazie, $mesaj, $newsletter];

$fisier = fopen(FISIER_REZERVARI, 'a');
fputcsv($fisier, $rand);
fclose($fisier);

// 5. Trimitem browserul la pagina de mulțumire (Post/Redirect/Get)
header('Location: multumim.php');
exit;
SFARSIT_FISIER
cat > rezervare.php <<'SFARSIT_FISIER'
<?php
require 'parti/functii.php';
$titlu = 'Rezervare | Boabe';
$pagina = 'rezervare.php';
require 'parti/antet.php';
?>
    <main>
        <h1>Rezervați o masă</h1>
        <p>Completați formularul și vă păstrăm masa 15 minute după ora aleasă.</p>

        <form action="rezerva.php" method="post">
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

<?php require 'parti/subsol.php'; ?>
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

/* Lab 8: deschis sau închis */
.stare {
    display: inline-block;
    padding: 4px 12px;
    border-radius: 16px;
    font-weight: bold;
}

.deschis {
    background-color: #d4edda;
    color: #1e5631;
}

.inchis {
    background-color: #f3e3e6;
    color: #8b1e3f;
}

/* Lab 9: mesajele de eroare */
.erori {
    padding: 12px 12px 12px 32px;
    border-left: 4px solid #b00020;
    background-color: #fbe9eb;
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
cat > parti/antet.php <<'SFARSIT_FISIER'
<?php
// Începutul fiecărei pagini. Înainte de include, pagina stabilește $titlu și $pagina.
$linkuri = [
    'index.php' => 'Acasă',
    'meniu.php' => 'Meniu',
    'contact.php' => 'Contact',
    'rezervare.php' => 'Rezervare',
];
?>
<!DOCTYPE html>
<html lang="ro">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title><?= $titlu ?></title>
    <link rel="stylesheet" href="/css/stil.css">
</head>
<body>
    <header>
        <img src="/imagini/logo.svg" alt="Boabe" width="64" height="64">
        <nav>
            <ul>
<?php foreach ($linkuri as $adresa => $text): ?>
<?php if ($adresa == $pagina): ?>
                <li><a href="/<?= $adresa ?>" class="activ"><?= $text ?></a></li>
<?php else: ?>
                <li><a href="/<?= $adresa ?>"><?= $text ?></a></li>
<?php endif; ?>
<?php endforeach; ?>
            </ul>
        </nav>
    </header>
SFARSIT_FISIER
cat > parti/functii.php <<'SFARSIT_FISIER'
<?php
// Funcțiile folosite pe toate paginile site-ului

date_default_timezone_set('Europe/Bucharest');

// Prețul afișat: 12 -> "12 lei"; fără preț -> "-"
function pret($lei)
{
    if ($lei === null) {
        return '-';
    }
    return $lei . ' lei';
}

// Este cafeneaua deschisă acum?
function esteDeschis()
{
    $zi = date('N');     // ziua săptămânii: 1 = luni ... 7 = duminică
    $ora = date('H:i');  // ora, de exemplu 14:05

    if ($zi <= 5) {
        return $ora >= '07:30' && $ora < '20:00';
    }
    return $ora >= '09:00' && $ora < '18:00';
}

// Lab 9: textul venit de la vizitator, făcut sigur pentru HTML
function e($text)
{
    return htmlspecialchars($text);
}

// Lab 9: produsele al căror nume conține textul căutat
function cauta($produse, $text)
{
    $gasite = [];
    foreach ($produse as $produs) {
        if (mb_stripos($produs['nume'], $text) !== false) {
            $gasite[] = $produs;
        }
    }
    return $gasite;
}

// Lab 9: fișierul cu rezervări, în afara folderului site-ului
const FISIER_REZERVARI = '/home/student/date/rezervari.csv';
SFARSIT_FISIER
cat > parti/subsol.php <<'SFARSIT_FISIER'
    <footer>
        <p>Strada Teilor nr. 12 · Luni - Vineri: 7:30 - 20:00 · Sâmbătă - Duminică: 9:00 - 18:00</p>
        <p>© <?= date('Y') ?> Boabe</p>
    </footer>
</body>
</html>
SFARSIT_FISIER

echo "    Pregatesc folderul cu date: $DATE"
if [ -d "$DATE" ]; then
    VECHI="$DATE-vechi-$(date +%H%M%S)"
    mv "$DATE" "$VECHI"
    echo "    Exista deja un folder cu date. L-am mutat in $VECHI"
fi
mkdir -p "$DATE"
Z1=$(TZ=Europe/Bucharest date -d '+1 day' +%F)
Z2=$(TZ=Europe/Bucharest date -d '+2 days' +%F)
Z3=$(TZ=Europe/Bucharest date -d '+3 days' +%F)
ACUM=$(TZ=Europe/Bucharest date '+%F %T')
cat > "$DATE/rezervari.csv" <<SFARSIT_FISIER
"$ACUM",$Z1,09:00,2,interior,"Ana Popescu",0722123456,ana@example.com,,,da
"$ACUM",$Z1,12:30,4,terasa,"Mihai Ionescu",0733111222,,afaceri,"O masă lângă priză, vă rog.",nu
"$ACUM",$Z1,18:00,6,interior,"Ioana Rădulescu",0744555666,ioana@example.com,aniversare,"Aducem noi tortul.",da
"$ACUM",$Z2,10:15,1,interior,"Radu Marin",0755000111,,,,nu
"$ACUM",$Z2,17:00,3,terasa,"<script>document.querySelector('h1').textContent='Titlu modificat'</script>",0766222333,,,,nu
"$ACUM",$Z3,08:00,2,interior,"Elena Dumitru",0777888999,elena@example.com,,"Cu lapte vegetal, dacă se poate.",da
SFARSIT_FISIER
sudo chgrp -R www-data "$DATE"
chmod 770 "$DATE"
chmod 664 "$DATE/rezervari.csv"

echo "==> 4/5 Configurez Nginx sa serveasca $SITE"
chmod o+x "$HOME"
sudo tee /etc/nginx/sites-available/default > /dev/null <<EOF
server {
    listen 80 default_server;
    listen [::]:80 default_server;

    root $SITE;
    index index.php index.html;

    location / {
        try_files \$uri \$uri/ =404;
    }

    location ~ \.php\$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass unix:/run/php/php$PHPV-fpm.sock;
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
