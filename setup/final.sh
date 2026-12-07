#!/usr/bin/env bash
# Starea finala, dupa Laboratorul 22
# Rulare: curl -fsSL https://raw.githubusercontent.com/dariaandone/pw-labs/main/setup/final.sh | bash
set -e

SITE="$HOME/site"
DATE="$HOME/date"

echo "==> 1/6 Instalez Nginx, PHP si MySQL (prima data dureaza cateva minute)"
sudo apt-get update -qq -o Acquire::Check-Date=false
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq nginx curl php-fpm php-cli php-mbstring php-mysql mysql-server > /dev/null
PHPV=$(php -r 'echo PHP_MAJOR_VERSION . "." . PHP_MINOR_VERSION;')

echo "==> 2/6 Pornesc PHP-FPM (php$PHPV-fpm) si MySQL"
sudo service php$PHPV-fpm start > /dev/null || sudo service php$PHPV-fpm restart > /dev/null
# Clientul mysql trimite textul in UTF-8 (altfel diacriticele se strica in baza de date)
printf '[client]\ndefault-character-set = utf8mb4\n' | sudo tee /etc/mysql/conf.d/romana.cnf > /dev/null
sudo service mysql start > /dev/null 2>&1 || true
# In container, folderul socketului ramane uneori 700: doar root s-ar putea conecta
sudo chmod 755 /var/run/mysqld 2> /dev/null || true
for i in $(seq 1 30); do
    sudo mysqladmin ping > /dev/null 2>&1 && break
    sleep 1
done
if ! sudo mysqladmin ping > /dev/null 2>&1; then
    echo "MySQL nu a pornit. Chemati profesorul."
    exit 1
fi

echo "==> 3/6 Pregatesc folderul site-ului: $SITE"
if [ -d "$SITE" ]; then
    VECHI="$SITE-vechi-$(date +%H%M%S)"
    mv "$SITE" "$VECHI"
    echo "    Exista deja un site. L-am mutat in $VECHI"
fi
mkdir -p "$SITE"
cd "$SITE"
mkdir -p admin api css imagini js parti
cat > admin/disponibil.php <<'SFARSIT_FISIER'
<?php
// Lab 22: schimba disponibilitatea unui produs. Primeste si trimite JSON.
// Cerere: POST {"id": 3, "disponibil": false}
require '../parti/functii.php';
pornesteSesiunea();

header('Content-Type: application/json; charset=utf-8');

// Fara autentificare: 401 si un raspuns JSON, nu o redirectionare spre login.php
if (empty($_SESSION['utilizator_id'])) {
    http_response_code(401);
    echo json_encode(['eroare' => 'Nu sunteți autentificat.'], JSON_UNESCAPED_UNICODE);
    exit;
}

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    http_response_code(405);
    echo json_encode(['eroare' => 'Folosiți POST.'], JSON_UNESCAPED_UNICODE);
    exit;
}

// Corpul cererii e un text JSON, nu un formular: $_POST e gol
$date = json_decode(file_get_contents('php://input'), true);
$id = $date['id'] ?? null;
$disponibil = $date['disponibil'] ?? null;

if (!is_int($id) || !is_bool($disponibil)) {
    http_response_code(422);
    echo json_encode(['eroare' => 'Date greșite.'], JSON_UNESCAPED_UNICODE);
    exit;
}

$cerere = db()->prepare('UPDATE produse SET disponibil = :disponibil WHERE id = :id');
$cerere->execute(['disponibil' => $disponibil ? 1 : 0, 'id' => $id]);

// rowCount() e 0 si daca valoarea era deja aceeasi, deci verificam ca produsul exista
$verificare = db()->prepare('SELECT disponibil FROM produse WHERE id = :id');
$verificare->execute(['id' => $id]);
$produs = $verificare->fetch();

if ($produs === false) {
    http_response_code(404);
    echo json_encode(['eroare' => 'Produsul nu există.'], JSON_UNESCAPED_UNICODE);
    exit;
}

echo json_encode(['id' => $id, 'disponibil' => (bool) $produs['disponibil']]);
SFARSIT_FISIER
cat > admin/iesire.php <<'SFARSIT_FISIER'
<?php
require '../parti/functii.php';
pornesteSesiunea();

$_SESSION = [];
session_destroy();

header('Location: login.php');
exit;
SFARSIT_FISIER
cat > admin/login.php <<'SFARSIT_FISIER'
<?php
require '../parti/functii.php';
pornesteSesiunea();

$eroare = '';
$numeUtilizator = '';

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $numeUtilizator = trim($_POST['utilizator'] ?? '');
    $parola = $_POST['parola'] ?? '';

    // Lab 18: cautam utilizatorul in baza de date
    $cerere = db()->prepare(
        'SELECT id, nume_utilizator, parola_hash FROM utilizatori WHERE nume_utilizator = :nume'
    );
    $cerere->execute(['nume' => $numeUtilizator]);
    $utilizator = $cerere->fetch();

    if ($utilizator !== false && password_verify($parola, $utilizator['parola_hash'])) {
        session_regenerate_id(true);
        $_SESSION['utilizator_id'] = $utilizator['id'];
        $_SESSION['utilizator'] = $utilizator['nume_utilizator'];
        header('Location: rezervari.php');
        exit;
    }
    $eroare = 'Utilizator sau parolă greșită.';
}

$titlu = 'Autentificare | Boabe';
$pagina = '';
require '../parti/antet.php';
?>
    <main>
        <h1>Panoul de administrare</h1>

<?php if ($eroare !== ''): ?>
        <p class="erori"><?= e($eroare) ?></p>
<?php endif; ?>

        <form action="login.php" method="post">
            <p>
                <label for="utilizator">Utilizator</label>
                <input type="text" id="utilizator" name="utilizator" required autocomplete="username"
                       value="<?= e($numeUtilizator) ?>">
            </p>
            <p>
                <label for="parola">Parolă</label>
                <input type="password" id="parola" name="parola" required autocomplete="current-password">
            </p>
            <button type="submit">Intră</button>
        </form>
    </main>

<?php require '../parti/subsol.php'; ?>
SFARSIT_FISIER
cat > admin/produs-modifica.php <<'SFARSIT_FISIER'
<?php
require '../parti/functii.php';
require '../parti/doar-admin.php';

$categorii = db()->query('SELECT id, nume FROM categorii ORDER BY id')->fetchAll(PDO::FETCH_KEY_PAIR);

// Ce produs modificam: id-ul vine din adresa, produs-modifica.php?id=3
$id = $_GET['id'] ?? '';
$produs = false;
if (ctype_digit($id)) {
    $cerere = db()->prepare(
        'SELECT nume, descriere, pret, pret_mare, categorie_id, disponibil FROM produse WHERE id = :id'
    );
    $cerere->execute(['id' => $id]);
    $produs = $cerere->fetch();
}
if ($produs === false) {
    http_response_code(404);
    exit('Produsul nu există.');
}

$erori = [];

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    [$produs, $erori] = verificaProdus($_POST, $categorii);

    if (count($erori) === 0) {
        $cerere = db()->prepare(
            'UPDATE produse
             SET nume = :nume, descriere = :descriere, pret = :pret, pret_mare = :pret_mare,
                 categorie_id = :categorie_id, disponibil = :disponibil
             WHERE id = :id'
        );
        $cerere->execute([
            'nume'         => $produs['nume'],
            'descriere'    => $produs['descriere'] === '' ? null : $produs['descriere'],
            'pret'         => $produs['pret'],
            'pret_mare'    => $produs['pret_mare'] === '' ? null : $produs['pret_mare'],
            'categorie_id' => $produs['categorie_id'],
            'disponibil'   => $produs['disponibil'],
            'id'           => $id,
        ]);

        seteazaMesaj('Produsul „' . $produs['nume'] . '” a fost modificat.');
        header('Location: produse.php');
        exit;
    }
    http_response_code(422);
}

$titlu = 'Modifică produsul | Boabe';
$pagina = '';
$textButon = 'Salvează modificările';
require '../parti/antet.php';
?>
    <main>
        <h1>Modifică produsul</h1>
<?php require '../parti/meniu-admin.php'; ?>
<?php require '../parti/formular-produs.php'; ?>
    </main>

<?php require '../parti/subsol.php'; ?>
SFARSIT_FISIER
cat > admin/produs-nou.php <<'SFARSIT_FISIER'
<?php
require '../parti/functii.php';
require '../parti/doar-admin.php';

// Categoriile, ca lista id => nume: [1 => 'Cafea', 2 => 'Deserturi', ...]
$categorii = db()->query('SELECT id, nume FROM categorii ORDER BY id')->fetchAll(PDO::FETCH_KEY_PAIR);

// Formularul gol, la prima deschidere
$produs = ['nume' => '', 'descriere' => '', 'pret' => '', 'pret_mare' => '', 'categorie_id' => '', 'disponibil' => 1];
$erori = [];

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    [$produs, $erori] = verificaProdus($_POST, $categorii);

    if (count($erori) === 0) {
        $cerere = db()->prepare(
            'INSERT INTO produse (nume, descriere, pret, pret_mare, categorie_id, disponibil)
             VALUES (:nume, :descriere, :pret, :pret_mare, :categorie_id, :disponibil)'
        );
        $cerere->execute([
            'nume'         => $produs['nume'],
            'descriere'    => $produs['descriere'] === '' ? null : $produs['descriere'],
            'pret'         => $produs['pret'],
            'pret_mare'    => $produs['pret_mare'] === '' ? null : $produs['pret_mare'],
            'categorie_id' => $produs['categorie_id'],
            'disponibil'   => $produs['disponibil'],
        ]);

        seteazaMesaj('Produsul „' . $produs['nume'] . '” a fost adăugat.');
        header('Location: produse.php');
        exit;
    }
    http_response_code(422);
}

$titlu = 'Produs nou | Boabe';
$pagina = '';
$textButon = 'Adaugă produsul';
require '../parti/antet.php';
?>
    <main>
        <h1>Produs nou</h1>
<?php require '../parti/meniu-admin.php'; ?>
<?php require '../parti/formular-produs.php'; ?>
    </main>

<?php require '../parti/subsol.php'; ?>
SFARSIT_FISIER
cat > admin/produs-sterge.php <<'SFARSIT_FISIER'
<?php
require '../parti/functii.php';
require '../parti/doar-admin.php';

// Lab 17: stergerea se face doar cu POST
if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    http_response_code(405);
    exit('Folosiți butonul Șterge din lista de produse.');
}

$id = $_POST['id'] ?? '';
if (ctype_digit($id)) {
    $cerere = db()->prepare('DELETE FROM produse WHERE id = :id');
    $cerere->execute(['id' => $id]);

    if ($cerere->rowCount() === 1) {
        seteazaMesaj('Produsul a fost șters.');
    } else {
        seteazaMesaj('Produsul nu mai există.');
    }
}

header('Location: produse.php');
exit;
SFARSIT_FISIER
cat > admin/produse.php <<'SFARSIT_FISIER'
<?php
require '../parti/functii.php';
require '../parti/doar-admin.php';

// Lab 17: toate produsele, si cele indisponibile, si cele fara categorie
$produse = db()->query(
    'SELECT p.id, p.nume, p.pret, p.pret_mare, p.disponibil, c.nume AS categorie
     FROM produse p
     LEFT JOIN categorii c ON c.id = p.categorie_id
     ORDER BY c.id, p.nume'
)->fetchAll();

$mesaj = preiaMesaj();

$titlu = 'Produse | Boabe';
$pagina = '';
require '../parti/antet.php';
?>
    <main>
        <h1>Produse</h1>
<?php require '../parti/meniu-admin.php'; ?>

<?php if ($mesaj !== ''): ?>
        <p class="succes"><?= e($mesaj) ?></p>
<?php endif; ?>

        <p><a href="produs-nou.php">Adaugă un produs</a></p>

        <table>
            <thead>
                <tr>
                    <th>Produs</th>
                    <th>Categoria</th>
                    <th>Preț</th>
                    <th>Mare</th>
                    <th>Disponibil</th>
                    <th>Acțiuni</th>
                </tr>
            </thead>
            <tbody>
<?php foreach ($produse as $p): ?>
                <tr>
                    <td><?= e($p['nume']) ?></td>
                    <td><?= e($p['categorie'] ?? '-') ?></td>
                    <td><?= pret($p['pret']) ?></td>
                    <td><?= pret($p['pret_mare']) ?></td>
                    <td class="disponibil" data-id="<?= $p['id'] ?>" data-nume="<?= e($p['nume']) ?>" data-disponibil="<?= $p['disponibil'] ?>"><?= $p['disponibil'] ? 'da' : 'nu' ?></td>
                    <td>
                        <a href="produs-modifica.php?id=<?= $p['id'] ?>">Modifică</a>
                        <form action="produs-sterge.php" method="post" class="sterge" data-nume="<?= e($p['nume']) ?>">
                            <input type="hidden" name="id" value="<?= $p['id'] ?>">
                            <button type="submit">Șterge</button>
                        </form>
                    </td>
                </tr>
<?php endforeach; ?>
            </tbody>
        </table>

        <dialog id="confirmare-stergere" aria-labelledby="titlu-confirmare">
            <h2 id="titlu-confirmare">Ștergeți produsul?</h2>
            <p><strong id="produs-de-sters"></strong> va dispărea din meniu și din panou. Ștergerea nu poate fi anulată.</p>
            <button type="button" id="sterge-confirmat">Șterge</button>
            <button type="button" id="renunta-stergere" class="secundar" autofocus>Renunță</button>
        </dialog>
    </main>

<?php require '../parti/subsol.php'; ?>
SFARSIT_FISIER
cat > admin/rezervari.php <<'SFARSIT_FISIER'
<?php
require '../parti/functii.php';
require '../parti/doar-admin.php';

// Lab 16: ziua aleasa in filtru; fara filtru sau cu o valoare gresita, ziua de azi
$zi = $_GET['zi'] ?? '';
if (!preg_match('/^[0-9]{4}-[0-9]{2}-[0-9]{2}$/', $zi)) {
    $zi = date('Y-m-d');
}

// Lab 16: instructiune pregatita. Valoarea pleaca separat de textul comenzii.
$cerere = db()->prepare(
    'SELECT data, ora, persoane, zona, nume, telefon, mesaj
     FROM rezervari
     WHERE data = :zi
     ORDER BY ora'
);
$cerere->execute(['zi' => $zi]);
$rezervari = $cerere->fetchAll();

$totalPersoane = 0;
foreach ($rezervari as $r) {
    $totalPersoane += $r['persoane'];
}

$titlu = 'Rezervări | Boabe';
$pagina = '';
require '../parti/antet.php';
?>
    <main>
        <h1>Rezervări</h1>
<?php require '../parti/meniu-admin.php'; ?>

        <form action="rezervari.php" method="get">
            <p>
                <label for="zi">Ziua</label>
                <input type="date" id="zi" name="zi" value="<?= e($zi) ?>">
            </p>
            <button type="submit">Arată</button>
        </form>

        <p><?= count($rezervari) ?> rezervări, <?= $totalPersoane ?> persoane.</p>

        <table>
            <thead>
                <tr>
                    <th>Data</th>
                    <th>Ora</th>
                    <th>Pers.</th>
                    <th>Zona</th>
                    <th>Nume</th>
                    <th>Telefon</th>
                    <th>Mesaj</th>
                </tr>
            </thead>
            <tbody>
<?php foreach ($rezervari as $r): ?>
                <tr>
                    <td><?= e($r['data']) ?></td>
                    <td><?= e(substr($r['ora'], 0, 5)) ?></td>
                    <td><?= e($r['persoane']) ?></td>
                    <td><?= e($r['zona']) ?></td>
                    <td><?= e($r['nume']) ?></td>
                    <td><?= e($r['telefon']) ?></td>
                    <td><?= e($r['mesaj']) ?></td>
                </tr>
<?php endforeach; ?>
            </tbody>
        </table>
    </main>

<?php require '../parti/subsol.php'; ?>
SFARSIT_FISIER
cat > api/ocupare.php <<'SFARSIT_FISIER'
<?php
// Lab 22: cate locuri sunt ocupate si cate libere intr-o zi, ca JSON.
// Folosire: /api/ocupare.php?zi=2026-12-24
require '../parti/functii.php';

// Cate persoane incap in fiecare zona
const LOCURI = ['interior' => 30, 'terasa' => 20];

header('Content-Type: application/json; charset=utf-8');

$zi = $_GET['zi'] ?? '';
if (!preg_match('/^[0-9]{4}-[0-9]{2}-[0-9]{2}$/', $zi)) {
    http_response_code(400);
    echo json_encode(['eroare' => 'Parametrul zi trebuie să fie o dată, de exemplu 2026-12-24.'], JSON_UNESCAPED_UNICODE);
    exit;
}

$cerere = db()->prepare(
    'SELECT zona, SUM(persoane) AS persoane FROM rezervari WHERE data = :zi GROUP BY zona'
);
$cerere->execute(['zi' => $zi]);
$ocupate = $cerere->fetchAll(PDO::FETCH_KEY_PAIR);

$raspuns = ['zi' => $zi];
foreach (LOCURI as $zona => $total) {
    $rezervate = (int) ($ocupate[$zona] ?? 0);
    $raspuns[$zona] = [
        'rezervate' => $rezervate,
        'libere'    => max(0, $total - $rezervate),
    ];
}

echo json_encode($raspuns, JSON_UNESCAPED_UNICODE | JSON_PRETTY_PRINT);
SFARSIT_FISIER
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

/* Lab 8: deschis sau inchis */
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

/* Lab 17: panoul de administrare */
.meniu-admin {
    margin-bottom: 1.5rem;
}

.succes {
    padding: 0.75rem 1rem;
    border-left: 4px solid #2e7d32;
    background-color: #e8f5e9;
}

.eroare-camp {
    display: block;
    margin-top: 0.25rem;
    color: #b00020;
    font-size: 0.9rem;
}

form.sterge {
    display: inline;
}

/* Lab 19: JavaScript */
#program li.azi {
    font-weight: bold;
}

#program li.azi::after {
    content: " (azi)";
}

.buton-meniu {
    display: none;
}

@media (max-width: 600px) {
    .js .buton-meniu {
        display: block;
        justify-self: auto;
        background-color: #6b3e26;
    }

    .js #meniu-principal {
        display: none;
    }

    .js #meniu-principal.afisat {
        display: block;
    }

    nav ul {
        flex-direction: column;
        align-items: center;
        gap: 8px;
    }
}

/* Lab 20: validarea in timp ce scrieti */
.eroare-camp:empty {
    display: none;
}

input[aria-invalid="true"] {
    border-color: #b00020;
}

.contor {
    display: block;
    margin-top: 0.25rem;
    font-size: 0.9rem;
    color: #6b5a4e;
}

.contor.aproape-plin {
    color: #b00020;
    font-weight: bold;
}

/* Lab 21: comanda mea */
td button {
    padding: 4px 12px;
}

#comanda {
    padding: 16px;
    border: 2px solid #6b3e26;
    border-radius: 8px;
}

/* Lab 21: confirmarea stergerii */
dialog {
    max-width: 420px;
    padding: 24px;
    border: none;
    border-radius: 8px;
}

dialog::backdrop {
    background-color: rgba(59, 42, 32, 0.6);
}

button.secundar {
    background-color: #e0d2c3;
    color: #3b2a20;
}

/* Lab 21: tema inchisa */
.tema-inchisa body {
    color: #efe3d6;
    background-color: #1f1712;
}

.tema-inchisa h1,
.tema-inchisa h2 {
    color: #e8c39e;
}

.tema-inchisa a {
    color: #f0a875;
}

.tema-inchisa input,
.tema-inchisa select,
.tema-inchisa textarea,
.tema-inchisa dialog {
    color: #efe3d6;
    background-color: #2d221b;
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
cat > index.php <<'SFARSIT_FISIER'
<?php
require 'parti/functii.php';
$titlu = 'Boabe, cafenea de cartier';
$pagina = 'index.php';
require 'parti/antet.php';
?>
    <main>
        <h1>Boabe, cafenea de cartier</h1>
<?php if (isset($_COOKIE['nume'])): ?>
        <p>Bună, <?= e($_COOKIE['nume']) ?>! Ne bucurăm să vă vedem din nou.</p>
<?php endif; ?>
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
            <p id="despre-mai-mult">La noi puteți lucra liniștiți: avem internet rapid, prize la fiecare masă și o terasă deschisă din aprilie până în octombrie.</p>
            <button type="button" id="buton-despre" aria-expanded="false" aria-controls="despre-mai-mult" hidden>Citește mai mult</button>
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
cat > js/site.js <<'SFARSIT_FISIER'
// JavaScript-ul site-ului Boabe
// Fiecare bucata verifica intai daca elementele ei exista pe pagina curenta.

console.log('site.js a pornit');

// Lab 19: ziua de azi, evidentiata in programul de pe pagina de contact
const programul = document.querySelectorAll('#program li');
if (programul.length === 2) {
    const zi = new Date().getDay(); // 0 = duminica, 1 = luni, ..., 6 = sambata
    const esteWeekend = zi === 0 || zi === 6;
    if (esteWeekend) {
        programul[1].classList.add('azi');
    } else {
        programul[0].classList.add('azi');
    }
}

// Lab 19: „Citeste mai mult” pe pagina principala
const butonDespre = document.querySelector('#buton-despre');
const despreMaiMult = document.querySelector('#despre-mai-mult');
if (butonDespre && despreMaiMult) {
    despreMaiMult.hidden = true;
    butonDespre.hidden = false;

    butonDespre.addEventListener('click', function () {
        despreMaiMult.hidden = !despreMaiMult.hidden;
        const deschis = !despreMaiMult.hidden;
        butonDespre.textContent = deschis ? 'Citește mai puțin' : 'Citește mai mult';
        butonDespre.setAttribute('aria-expanded', deschis);
    });
}

// Lab 19: meniul de navigare pe telefon
document.documentElement.classList.add('js');
const butonMeniu = document.querySelector('.buton-meniu');
const navigare = document.querySelector('#meniu-principal');
if (butonMeniu && navigare) {
    butonMeniu.addEventListener('click', function () {
        const deschis = navigare.classList.toggle('afisat');
        butonMeniu.setAttribute('aria-expanded', deschis);
    });
}

// Lab 20: contorul de caractere pentru mesaj
const campMesaj = document.querySelector('#mesaj');
const contorMesaj = document.querySelector('#contor-mesaj');
if (campMesaj && contorMesaj) {
    function actualizeazaContor() {
        const scrise = campMesaj.value.length;
        contorMesaj.textContent = `${scrise} / ${campMesaj.maxLength} caractere`;
        contorMesaj.classList.toggle('aproape-plin', campMesaj.maxLength - scrise < 50);
    }
    campMesaj.addEventListener('input', actualizeazaContor);
    actualizeazaContor();
}

// Lab 20: afiseaza sau sterge mesajul de eroare de langa un camp
function arataEroare(camp, text) {
    const loc = document.querySelector('#eroare-' + camp.id);
    if (loc) {
        loc.textContent = text;
    }
    camp.setAttribute('aria-invalid', text !== '' ? 'true' : 'false');
}

// Lab 20: verifica un formular dupa un set de reguli, camp cu camp.
// reguli = { idCamp: function (valoare) { return 'mesajul de eroare' sau ''; } }
function activeazaValidarea(formular, reguli) {
    // Mesajele noastre le inlocuiesc pe cele ale browserului
    formular.noValidate = true;

    for (const id in reguli) {
        const camp = formular.querySelector('#' + id);

        // Dupa ce vizitatorul a parasit campul o data, verificam la fiecare tasta
        camp.addEventListener('blur', function () {
            camp.dataset.atins = 'da';
            arataEroare(camp, reguli[id](camp.value));
        });
        camp.addEventListener('input', function () {
            if (camp.dataset.atins === 'da') {
                arataEroare(camp, reguli[id](camp.value));
            }
        });
    }

    formular.addEventListener('submit', function (eveniment) {
        let primulGresit = null;
        for (const id in reguli) {
            const camp = formular.querySelector('#' + id);
            camp.dataset.atins = 'da';
            const eroare = reguli[id](camp.value);
            arataEroare(camp, eroare);
            if (eroare !== '' && primulGresit === null) {
                primulGresit = camp;
            }
        }
        if (primulGresit !== null) {
            eveniment.preventDefault();
            primulGresit.focus();
        }
    });
}

// Lab 20: data de azi, dupa calendarul vizitatorului, in formatul 2026-12-07
function dataDeAzi() {
    const acum = new Date();
    const luna = String(acum.getMonth() + 1).padStart(2, '0');
    const zi = String(acum.getDate()).padStart(2, '0');
    return `${acum.getFullYear()}-${luna}-${zi}`;
}

// Lab 20: regulile formularului de rezervare, aceleasi ca in rezerva.php
const formularRezervare = document.querySelector('#formular-rezervare');
if (formularRezervare) {
    activeazaValidarea(formularRezervare, {
        nume: function (valoare) {
            if (valoare.trim() === '') {
                return 'Scrieți numele.';
            }
            return valoare.trim().length > 100 ? 'Numele poate avea cel mult 100 de caractere.' : '';
        },
        telefon: function (valoare) {
            return /^0[0-9]{9}$/.test(valoare) ? '' : 'Telefonul are 10 cifre și începe cu 0, de exemplu 0722123456.';
        },
        email: function (valoare) {
            if (valoare === '') {
                return '';
            }
            return /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(valoare) ? '' : 'Adresa de e-mail nu pare corectă.';
        },
        data: function (valoare) {
            if (valoare === '') {
                return 'Alegeți data.';
            }
            return valoare < dataDeAzi() ? 'Alegeți o dată de azi încolo.' : '';
        },
        ora: function (valoare) {
            if (valoare === '') {
                return 'Alegeți ora.';
            }
            return valoare < '07:30' || valoare > '19:30' ? 'Rezervăm între 07:30 și 19:30.' : '';
        },
        persoane: function (valoare) {
            const numar = Number(valoare);
            if (valoare === '' || !Number.isInteger(numar) || numar < 1 || numar > 10) {
                return 'Între 1 și 10 persoane.';
            }
            return '';
        },
    });
}

// Lab 20: regulile formularului de produs din panou, aceleasi ca in verificaProdus()
const formularProdus = document.querySelector('#formular-produs');
if (formularProdus) {
    const regulaPret = /^[0-9]{1,4}([.,][0-9]{1,2})?$/;

    activeazaValidarea(formularProdus, {
        nume: function (valoare) {
            const nume = valoare.trim();
            return nume === '' || nume.length > 100 ? 'Scrieți numele (cel mult 100 de caractere).' : '';
        },
        pret: function (valoare) {
            const pret = valoare.trim();
            if (!regulaPret.test(pret) || Number(pret.replace(',', '.')) <= 0) {
                return 'Scrieți un preț mai mare decât 0, de exemplu 12 sau 12,50.';
            }
            return '';
        },
        pret_mare: function (valoare) {
            const pret = valoare.trim();
            return pret === '' || regulaPret.test(pret) ? '' : 'Prețul porției mari trebuie să fie un număr, de exemplu 15 sau 15,50. Lăsați gol dacă nu există.';
        },
        categorie_id: function (valoare) {
            return valoare === '' ? 'Alegeți o categorie din listă.' : '';
        },
    });
}

// Lab 21: pretul afisat, ca functia pret() din PHP: 12 -> "12 lei", 12.5 -> "12,50 lei"
function formateazaPret(lei) {
    return lei.toFixed(2).replace('.', ',').replace(',00', '') + ' lei';
}

// Lab 21: „Comanda mea” pe pagina de meniu
const sectiuneComanda = document.querySelector('#comanda');
if (sectiuneComanda) {
    const listaComanda = document.querySelector('#lista-comanda');
    const totalComanda = document.querySelector('#total-comanda');
    let total = 0;

    // O coloana noua in fiecare tabel, cu un buton pe fiecare rand
    document.querySelectorAll('main thead tr').forEach(function (rand) {
        const cap = document.createElement('th');
        cap.textContent = 'Comandă';
        rand.append(cap);
    });

    document.querySelectorAll('tr[data-pret]').forEach(function (rand) {
        const buton = document.createElement('button');
        buton.type = 'button';
        buton.textContent = 'Adaugă';

        buton.addEventListener('click', function () {
            const pret = Number(rand.dataset.pret);
            const element = document.createElement('li');
            element.textContent = `${rand.dataset.nume}, ${formateazaPret(pret)}`;
            listaComanda.append(element);

            total = total + pret;
            totalComanda.textContent = formateazaPret(total);
            sectiuneComanda.hidden = false;
        });

        const celula = document.createElement('td');
        celula.append(buton);
        rand.append(celula);
    });

    document.querySelector('#goleste-comanda').addEventListener('click', function () {
        listaComanda.replaceChildren();
        total = 0;
        totalComanda.textContent = formateazaPret(0);
        sectiuneComanda.hidden = true;
    });
}

// Lab 21: confirmarea stergerii unui produs, cu un mesaj in pagina
const dialogStergere = document.querySelector('#confirmare-stergere');
if (dialogStergere) {
    let formularDeTrimis = null;

    document.querySelectorAll('form.sterge').forEach(function (formular) {
        formular.addEventListener('submit', function (eveniment) {
            eveniment.preventDefault();
            formularDeTrimis = formular;
            document.querySelector('#produs-de-sters').textContent = formular.dataset.nume;
            dialogStergere.showModal();
        });
    });

    document.querySelector('#sterge-confirmat').addEventListener('click', function () {
        dialogStergere.close();
        formularDeTrimis.submit();
    });

    document.querySelector('#renunta-stergere').addEventListener('click', function () {
        dialogStergere.close();
    });
}

// Lab 21: tema inchisa, tinuta minte de browser intre vizite
const butonTema = document.querySelector('#buton-tema');
if (butonTema) {
    function aplicaTema(inchisa) {
        document.documentElement.classList.toggle('tema-inchisa', inchisa);
        butonTema.setAttribute('aria-pressed', inchisa);
        butonTema.textContent = inchisa ? 'Temă deschisă' : 'Temă închisă';
    }

    let temaSalvata = null;
    try {
        temaSalvata = localStorage.getItem('tema');
    } catch (eroare) {
        // Unele browsere, de exemplu in anumite ferestre private, nu dau voie
    }
    aplicaTema(temaSalvata === 'inchisa');
    butonTema.hidden = false;

    butonTema.addEventListener('click', function () {
        const inchisa = !document.documentElement.classList.contains('tema-inchisa');
        aplicaTema(inchisa);
        try {
            localStorage.setItem('tema', inchisa ? 'inchisa' : 'deschisa');
        } catch (eroare) {
            // Tema se schimba, doar ca nu va fi tinuta minte
        }
    });
}

// Lab 21: textul fara diacritice si cu litere mici: „Briosa” -> „briosa”
function simplifica(text) {
    return text.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase();
}

// Lab 21: cautarea din meniu filtreaza randurile in timp ce scrieti
const campCautare = document.querySelector('#q');
const niciunRezultat = document.querySelector('#niciun-rezultat');
if (campCautare && niciunRezultat) {
    campCautare.addEventListener('input', function () {
        const cautat = simplifica(campCautare.value.trim());
        let gasite = 0;

        document.querySelectorAll('main table').forEach(function (tabel) {
            let gasiteInTabel = 0;
            tabel.querySelectorAll('tr[data-nume]').forEach(function (rand) {
                const sePotriveste = simplifica(rand.dataset.nume).includes(cautat);
                rand.hidden = !sePotriveste;
                if (sePotriveste) {
                    gasiteInTabel = gasiteInTabel + 1;
                }
            });
            tabel.hidden = gasiteInTabel === 0;
            gasite = gasite + gasiteInTabel;
        });

        niciunRezultat.hidden = gasite > 0;
    });
}

// Lab 22: locurile libere din ziua aleasa, cerute serverului fara reincarcarea paginii
const campData = document.querySelector('#data');
const locuriLibere = document.querySelector('#locuri-libere');
if (campData && locuriLibere) {
    async function arataLocurileLibere() {
        if (campData.value === '') {
            locuriLibere.textContent = '';
            return;
        }

        locuriLibere.textContent = 'Verificăm locurile libere...';
        try {
            const raspuns = await fetch('/api/ocupare.php?zi=' + encodeURIComponent(campData.value));
            if (!raspuns.ok) {
                throw new Error('Serverul a răspuns cu ' + raspuns.status);
            }
            const date = await raspuns.json();
            locuriLibere.textContent =
                `Mai sunt ${date.interior.libere} locuri înăuntru și ${date.terasa.libere} pe terasă.`;
        } catch (eroare) {
            console.log(eroare);
            locuriLibere.textContent = 'Nu am putut verifica locurile libere. Puteți trimite rezervarea oricum.';
        }
    }

    campData.addEventListener('change', arataLocurileLibere);
}

// Lab 22: disponibilitatea unui produs, schimbata din panou fara reincarcare
document.querySelectorAll('td.disponibil').forEach(function (celula) {
    const caseta = document.createElement('input');
    caseta.type = 'checkbox';
    caseta.checked = celula.dataset.disponibil === '1';
    caseta.setAttribute('aria-label', 'Disponibil: ' + celula.dataset.nume);
    celula.replaceChildren(caseta);

    caseta.addEventListener('change', async function () {
        caseta.disabled = true;
        try {
            const raspuns = await fetch('disponibil.php', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ id: Number(celula.dataset.id), disponibil: caseta.checked }),
            });
            const date = await raspuns.json();
            if (!raspuns.ok) {
                throw new Error(date.eroare);
            }
            caseta.checked = date.disponibil;
        } catch (eroare) {
            // Modificarea nu a ajuns in baza de date: caseta revine cum era
            caseta.checked = !caseta.checked;
            alertaPanou('Nu s-a putut salva: ' + eroare.message);
        } finally {
            caseta.disabled = false;
        }
    });
});

// Lab 22: un mesaj de eroare in panou, deasupra tabelului
function alertaPanou(text) {
    let mesaj = document.querySelector('#mesaj-panou');
    if (!mesaj) {
        mesaj = document.createElement('p');
        mesaj.id = 'mesaj-panou';
        mesaj.className = 'erori';
        mesaj.setAttribute('role', 'alert');
        document.querySelector('main table').before(mesaj);
    }
    mesaj.textContent = text;
}
SFARSIT_FISIER
cat > meniu.php <<'SFARSIT_FISIER'
<?php
require 'parti/functii.php';

// Lab 16: cautarea dupa nume si filtrul pe categorie, din adresa
$q = trim($_GET['q'] ?? '');
$categorieAleasa = $_GET['categorie'] ?? '';

// Conditiile si valorile lor se adauga doar daca vizitatorul a cerut ceva
$conditii = ['p.disponibil = TRUE'];
$valori = [];
if ($q !== '') {
    $conditii[] = 'p.nume LIKE :q';
    $valori['q'] = '%' . $q . '%';
}
if (ctype_digit($categorieAleasa)) {
    $conditii[] = 'p.categorie_id = :categorie';
    $valori['categorie'] = $categorieAleasa;
}

$cerere = db()->prepare(
    'SELECT p.id, p.nume, p.pret, p.pret_mare, c.nume AS categorie
     FROM produse p
     JOIN categorii c ON c.id = p.categorie_id
     WHERE ' . implode(' AND ', $conditii) . '
     ORDER BY c.id, p.nume'
);
$cerere->execute($valori);
$produse = $cerere->fetchAll();

// Toate categoriile, pentru lista din formular
$toateCategoriile = db()->query('SELECT id, nume FROM categorii ORDER BY id')->fetchAll();

// Grupam produsele pe categorii: ['Cafea' => [...], 'Deserturi' => [...]]
$categorii = [];
foreach ($produse as $produs) {
    $categorii[$produs['categorie']][] = $produs;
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
            <p>
                <label for="categorie">Categoria</label>
                <select id="categorie" name="categorie">
                    <option value="">Toate</option>
<?php foreach ($toateCategoriile as $c): ?>
                    <option value="<?= $c['id'] ?>"<?= (string) $c['id'] === $categorieAleasa ? ' selected' : '' ?>><?= e($c['nume']) ?></option>
<?php endforeach; ?>
                </select>
            </p>
            <button type="submit">Caută</button>
        </form>

        <p id="niciun-rezultat" hidden>Niciun produs nu se potrivește.</p>

<?php if (count($produse) === 0): ?>
        <p>Niciun produs nu se potrivește. <a href="meniu.php">Tot meniul</a></p>
<?php endif; ?>

<?php foreach ($categorii as $categorie => $produseDinCategorie): ?>
        <table>
            <caption><?= e($categorie) ?></caption>
            <thead>
                <tr>
                    <th>Produs</th>
                    <th>Preț</th>
                    <th>Mare</th>
                </tr>
            </thead>
            <tbody>
<?php foreach ($produseDinCategorie as $produs): ?>
                <tr data-nume="<?= e($produs['nume']) ?>" data-pret="<?= e($produs['pret']) ?>">
                    <td><a href="produs.php?id=<?= $produs['id'] ?>"><?= e($produs['nume']) ?></a></td>
                    <td><?= pret($produs['pret']) ?></td>
                    <td><?= pret($produs['pret_mare']) ?></td>
                </tr>
<?php endforeach; ?>
            </tbody>
        </table>
<?php endforeach; ?>

        <section id="comanda" hidden>
            <h2>Comanda mea</h2>
            <ul id="lista-comanda"></ul>
            <p>Total: <strong id="total-comanda">0 lei</strong></p>
            <button type="button" id="goleste-comanda">Golește</button>
        </section>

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
cat > parti/antet.php <<'SFARSIT_FISIER'
<?php
// Inceputul fiecarei pagini. Inainte de include, pagina stabileste $titlu si $pagina.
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
    <title><?= e($titlu) ?></title>
    <link rel="stylesheet" href="/css/stil.css">
    <script src="/js/site.js" defer></script>
</head>
<body>
    <header>
        <img src="/imagini/logo.svg" alt="Boabe" width="64" height="64">
        <button type="button" class="buton-meniu" aria-expanded="false" aria-controls="meniu-principal">Meniu ☰</button>
        <nav id="meniu-principal">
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
cat > parti/config.php <<'SFARSIT_FISIER'
<?php
// Lab 15: conectarea la MySQL, cu utilizatorul aplicatiei din Lab 14.3
const DB_NUME = 'cafenea';
const DB_UTILIZATOR = 'boabe_app';
const DB_PAROLA = 'Cafea-Buna-2026';
SFARSIT_FISIER
cat > parti/doar-admin.php <<'SFARSIT_FISIER'
<?php
// Se include la inceputul fiecarei pagini de administrare.
// Cine nu s-a autentificat e trimis la login.php.
pornesteSesiunea();

// Lab 18: in sesiune sta id-ul utilizatorului autentificat
if (empty($_SESSION['utilizator_id'])) {
    header('Location: login.php');
    exit;
}
SFARSIT_FISIER
cat > parti/formular-produs.php <<'SFARSIT_FISIER'
<?php
// Lab 17: formularul unui produs, folosit la adaugare si la modificare.
// Pagina care il include stabileste $produs, $erori, $categorii si $textButon.
?>
<?php if (count($erori) > 0): ?>
        <p class="erori">Produsul nu a fost salvat. Corectați câmpurile marcate.</p>
<?php endif; ?>

        <form method="post" id="formular-produs">
            <p>
                <label for="nume">Nume</label>
                <input type="text" id="nume" name="nume" required maxlength="100" aria-describedby="eroare-nume"
                       value="<?= e($produs['nume']) ?>">
                <span class="eroare-camp" id="eroare-nume"><?= e($erori['nume'] ?? '') ?></span>
            </p>
            <p>
                <label for="descriere">Descriere</label>
                <textarea id="descriere" name="descriere" rows="3" maxlength="500" aria-describedby="eroare-descriere"><?= e($produs['descriere']) ?></textarea>
                <span class="eroare-camp" id="eroare-descriere"><?= e($erori['descriere'] ?? '') ?></span>
            </p>
            <p>
                <label for="pret">Preț (lei)</label>
                <input type="text" id="pret" name="pret" required inputmode="decimal" aria-describedby="eroare-pret"
                       value="<?= e($produs['pret']) ?>">
                <span class="eroare-camp" id="eroare-pret"><?= e($erori['pret'] ?? '') ?></span>
            </p>
            <p>
                <label for="pret_mare">Preț porție mare (lei, opțional)</label>
                <input type="text" id="pret_mare" name="pret_mare" inputmode="decimal" aria-describedby="eroare-pret_mare"
                       value="<?= e($produs['pret_mare']) ?>">
                <span class="eroare-camp" id="eroare-pret_mare"><?= e($erori['pret_mare'] ?? '') ?></span>
            </p>
            <p>
                <label for="categorie_id">Categoria</label>
                <select id="categorie_id" name="categorie_id" required aria-describedby="eroare-categorie_id">
                    <option value="">Alegeți</option>
<?php foreach ($categorii as $id => $numeCategorie): ?>
                    <option value="<?= $id ?>"<?= (string) $id === (string) $produs['categorie_id'] ? ' selected' : '' ?>><?= e($numeCategorie) ?></option>
<?php endforeach; ?>
                </select>
                <span class="eroare-camp" id="eroare-categorie_id"><?= e($erori['categorie_id'] ?? '') ?></span>
            </p>
            <p>
                <label><input type="checkbox" name="disponibil" value="1"<?= $produs['disponibil'] ? ' checked' : '' ?>> Disponibil acum</label>
            </p>
            <button type="submit"><?= e($textButon) ?></button>
            <a href="produse.php">Renunță</a>
        </form>
SFARSIT_FISIER
cat > parti/functii.php <<'SFARSIT_FISIER'
<?php
// Functiile folosite pe toate paginile site-ului

date_default_timezone_set('Europe/Bucharest');

// Pretul afisat: 12 -> "12 lei"; fara pret -> "-"
// Lab 15: din MySQL vine textul "12.00" -> "12 lei"; "12.50" -> "12,50 lei"
function pret($lei)
{
    if ($lei === null) {
        return '-';
    }
    $text = number_format($lei, 2, ',', '');
    return str_replace(',00', '', $text) . ' lei';
}

// Este cafeneaua deschisa acum?
function esteDeschis()
{
    $zi = date('N');     // ziua saptamanii: 1 = luni ... 7 = duminica
    $ora = date('H:i');  // ora, de exemplu 14:05

    if ($zi <= 5) {
        return $ora >= '07:30' && $ora < '20:00';
    }
    return $ora >= '09:00' && $ora < '18:00';
}

// Lab 9: textul venit de la vizitator, facut sigur pentru HTML
function e($text)
{
    return htmlspecialchars($text);
}

// Lab 9: produsele al caror nume contine textul cautat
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

// Lab 9: fisierul cu rezervari, in afara folderului site-ului
const FISIER_REZERVARI = '/home/student/date/rezervari.csv';

// Lab 10: porneste sesiunea, cu un cookie pe care JavaScript nu il poate citi
function pornesteSesiunea()
{
    session_set_cookie_params(['httponly' => true, 'samesite' => 'Lax']);
    session_start();
}

// Lab 15: conexiunea la baza de date, creata o singura data pe pagina
function db()
{
    static $pdo = null;
    if ($pdo === null) {
        require_once __DIR__ . '/config.php';
        try {
            $pdo = new PDO(
                'mysql:host=localhost;dbname=' . DB_NUME . ';charset=utf8mb4',
                DB_UTILIZATOR,
                DB_PAROLA,
                [
                    PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
                    PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
                ]
            );
        } catch (PDOException $eroare) {
            // Detaliile merg in jurnal, vizitatorul primeste un mesaj scurt
            error_log('Conectarea la MySQL a eșuat: ' . $eroare->getMessage());
            http_response_code(503);
            exit('Site-ul nu este disponibil acum. Reveniți în câteva minute.');
        }
        // Lab 16: MySQL foloseste acelasi fus orar ca PHP: +02:00 iarna, +03:00 vara
        $pdo->exec("SET time_zone = '" . date('P') . "'");
    }
    return $pdo;
}

// Lab 17: un mesaj afisat o singura data, pe pagina la care ajungeti dupa o redirectionare
function seteazaMesaj($text)
{
    $_SESSION['mesaj'] = $text;
}

function preiaMesaj()
{
    $text = $_SESSION['mesaj'] ?? '';
    unset($_SESSION['mesaj']);
    return $text;
}

// Lab 17: verifica datele unui produs trimise din formular.
// Intoarce valorile curatate si erorile, cate una pentru fiecare camp gresit.
function verificaProdus($date, $categorii)
{
    $produs = [
        'nume'         => trim($date['nume'] ?? ''),
        'descriere'    => trim($date['descriere'] ?? ''),
        'pret'         => str_replace(',', '.', trim($date['pret'] ?? '')),
        'pret_mare'    => str_replace(',', '.', trim($date['pret_mare'] ?? '')),
        'categorie_id' => $date['categorie_id'] ?? '',
        'disponibil'   => isset($date['disponibil']) ? 1 : 0,
    ];

    $erori = [];
    if ($produs['nume'] === '' || mb_strlen($produs['nume']) > 100) {
        $erori['nume'] = 'Scrieți numele (cel mult 100 de caractere).';
    }
    if (mb_strlen($produs['descriere']) > 500) {
        $erori['descriere'] = 'Descrierea poate avea cel mult 500 de caractere.';
    }
    if (!preg_match('/^[0-9]{1,4}(\.[0-9]{1,2})?$/', $produs['pret']) || $produs['pret'] <= 0) {
        $erori['pret'] = 'Scrieți un preț mai mare decât 0, de exemplu 12 sau 12,50.';
    }
    if ($produs['pret_mare'] !== '' && !preg_match('/^[0-9]{1,4}(\.[0-9]{1,2})?$/', $produs['pret_mare'])) {
        $erori['pret_mare'] = 'Prețul porției mari trebuie să fie un număr, de exemplu 15 sau 15,50. Lăsați gol dacă nu există.';
    }
    if (!array_key_exists($produs['categorie_id'], $categorii)) {
        $erori['categorie_id'] = 'Alegeți o categorie din listă.';
    }

    return [$produs, $erori];
}
SFARSIT_FISIER
cat > parti/meniu-admin.php <<'SFARSIT_FISIER'
        <p class="meniu-admin">
            Conectat ca <strong><?= e($_SESSION['utilizator']) ?></strong> ·
            <a href="rezervari.php">Rezervări</a> ·
            <a href="produse.php">Produse</a> ·
            <a href="iesire.php">Ieșire din panou</a>
        </p>
SFARSIT_FISIER
cat > parti/subsol.php <<'SFARSIT_FISIER'
    <footer>
        <p>Strada Teilor nr. 12 · Luni - Vineri: 7:30 - 20:00 · Sâmbătă - Duminică: 9:00 - 18:00</p>
        <p>© <?= date('Y') ?> Boabe</p>
        <p><button type="button" id="buton-tema" class="secundar" aria-pressed="false" hidden>Temă închisă</button></p>
    </footer>
</body>
</html>
SFARSIT_FISIER
cat > produs.php <<'SFARSIT_FISIER'
<?php
require 'parti/functii.php';

// Lab 16: un singur produs, dupa id-ul din adresa: produs.php?id=3
$id = $_GET['id'] ?? '';

$produs = false;
if (ctype_digit($id)) {
    $cerere = db()->prepare(
        'SELECT p.nume, p.descriere, p.pret, p.pret_mare, p.disponibil, c.nume AS categorie
         FROM produse p
         JOIN categorii c ON c.id = p.categorie_id
         WHERE p.id = :id'
    );
    $cerere->execute(['id' => $id]);
    $produs = $cerere->fetch();
}

// Niciun produs cu acest id: pagina nu exista
if ($produs === false) {
    http_response_code(404);
    $titlu = 'Produs inexistent | Boabe';
    $pagina = '';
    require 'parti/antet.php';
    ?>
    <main>
        <h1>Produsul nu există</h1>
        <p><a href="meniu.php">Înapoi la meniu</a></p>
    </main>
    <?php
    require 'parti/subsol.php';
    exit;
}

$titlu = $produs['nume'] . ' | Boabe';
$pagina = 'meniu.php';
require 'parti/antet.php';
?>
    <main>
        <p><a href="meniu.php">Meniu</a> / <?= e($produs['categorie']) ?></p>
        <h1><?= e($produs['nume']) ?></h1>

<?php if ($produs['descriere'] !== null): ?>
        <p><?= e($produs['descriere']) ?></p>
<?php endif; ?>

        <dl>
            <dt>Preț</dt>
            <dd><?= pret($produs['pret']) ?></dd>
<?php if ($produs['pret_mare'] !== null): ?>
            <dt>Porția mare</dt>
            <dd><?= pret($produs['pret_mare']) ?></dd>
<?php endif; ?>
        </dl>

<?php if (!$produs['disponibil']): ?>
        <p class="stare inchis">Momentan nu este disponibil.</p>
<?php endif; ?>
    </main>

<?php require 'parti/subsol.php'; ?>
SFARSIT_FISIER
cat > rezerva.php <<'SFARSIT_FISIER'
<?php
// Primeste formularul de rezervare: verifica datele, le salveaza, trimite la pagina de multumire
require 'parti/functii.php';

// Aici se ajunge doar prin trimiterea formularului
if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    header('Location: rezervare.php');
    exit;
}

// 1. Citim datele. Daca un camp lipseste, ?? pune in loc un text gol.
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

// 2. Verificam fiecare camp, cu aceleasi reguli ca in formular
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

// 3. Date gresite: afisam erorile si ne oprim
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

// 4. Datele sunt bune: le salvam in baza de date (Lab 16)
$cerere = db()->prepare(
    'INSERT INTO rezervari (data, ora, persoane, zona, nume, telefon, email, ocazie, mesaj, newsletter)
     VALUES (:data, :ora, :persoane, :zona, :nume, :telefon, :email, :ocazie, :mesaj, :newsletter)'
);
$cerere->execute([
    'data'       => $data,
    'ora'        => $ora,
    'persoane'   => $persoane,
    'zona'       => $zona,
    'nume'       => $nume,
    'telefon'    => $telefon,
    'email'      => $email === '' ? null : $email,
    'ocazie'     => $ocazie === '' ? null : $ocazie,
    'mesaj'      => $mesaj === '' ? null : $mesaj,
    'newsletter' => $newsletter === 'da' ? 1 : 0,
]);

// Lab 10: tinem minte numele vizitatorului 30 de zile, ca sa-l salutam
setcookie('nume', $nume, time() + 30 * 24 * 3600);

// 5. Trimitem browserul la pagina de multumire (Post/Redirect/Get)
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

        <form action="rezerva.php" method="post" id="formular-rezervare">
            <p>
                <label for="nume">Nume</label>
                <input type="text" id="nume" name="nume" required aria-describedby="eroare-nume">
                <span class="eroare-camp" id="eroare-nume"></span>
            </p>
            <p>
                <label for="telefon">Telefon</label>
                <input type="tel" id="telefon" name="telefon" required
                       pattern="0[0-9]{9}" title="10 cifre, începând cu 0, de exemplu 0722123456" aria-describedby="eroare-telefon">
                <span class="eroare-camp" id="eroare-telefon"></span>
            </p>
            <p>
                <label for="email">E-mail</label>
                <input type="email" id="email" name="email" aria-describedby="eroare-email">
                <span class="eroare-camp" id="eroare-email"></span>
            </p>
            <p>
                <label for="data">Data</label>
                <input type="date" id="data" name="data" required aria-describedby="eroare-data">
                <span class="eroare-camp" id="eroare-data"></span>
                <span class="contor" id="locuri-libere" aria-live="polite"></span>
            </p>
            <p>
                <label for="ora">Ora</label>
                <input type="time" id="ora" name="ora" required min="07:30" max="19:30" aria-describedby="eroare-ora">
                <span class="eroare-camp" id="eroare-ora"></span>
            </p>
            <p>
                <label for="persoane">Număr de persoane</label>
                <input type="number" id="persoane" name="persoane" required min="1" max="10" aria-describedby="eroare-persoane">
                <span class="eroare-camp" id="eroare-persoane"></span>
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
                <textarea id="mesaj" name="mesaj" rows="4" maxlength="500" aria-describedby="contor-mesaj"></textarea>
                <span class="contor" id="contor-mesaj"></span>
            </p>
            <p>
                <label><input type="checkbox" name="newsletter" value="da"> Vreau să primesc oferta săptămânii pe e-mail</label>
            </p>

            <button type="submit">Trimite rezervarea</button>
        </form>
    </main>

<?php require 'parti/subsol.php'; ?>
SFARSIT_FISIER

echo "    Pregatesc folderul cu date: $DATE"
if [ -d "$DATE" ]; then
    VECHI="$DATE-vechi-$(date +%H%M%S)"
    mv "$DATE" "$VECHI"
    echo "    Exista deja un folder cu date. L-am mutat in $VECHI"
fi
mkdir -p "$DATE"
Zm9=$(date -d '-9 days' +%F)
Zm8=$(date -d '-8 days' +%F)
Zm7=$(date -d '-7 days' +%F)
Zm6=$(date -d '-6 days' +%F)
Zm5=$(date -d '-5 days' +%F)
Zm4=$(date -d '-4 days' +%F)
Zm3=$(date -d '-3 days' +%F)
Zm2=$(date -d '-2 days' +%F)
Zm1=$(date -d '-1 days' +%F)
Zp0=$(date -d '+0 days' +%F)
Zp1=$(date -d '+1 days' +%F)
Zp2=$(date -d '+2 days' +%F)
Zp3=$(date -d '+3 days' +%F)
Zp4=$(date -d '+4 days' +%F)
Zp5=$(date -d '+5 days' +%F)
Zp6=$(date -d '+6 days' +%F)
Zp7=$(date -d '+7 days' +%F)
Zp8=$(date -d '+8 days' +%F)
Zp9=$(date -d '+9 days' +%F)
Zp10=$(date -d '+10 days' +%F)
Zp11=$(date -d '+11 days' +%F)
Zp12=$(date -d '+12 days' +%F)
cat > "$DATE/rezervari.csv" <<SFARSIT_FISIER
"$Zm9 10:52:00",$Zm6,18:00,5,interior,"Sorin Dinu",0757938347,sorin@example.com,,"Avem un cărucior pentru copil.",da
"$Zm9 10:49:00",$Zm6,19:30,5,terasa,"Sorin Dinu",0778932879,,,"Avem un cărucior pentru copil.",nu
"$Zm9 10:15:00",$Zm6,19:30,1,interior,"Ștefan Ilie",0709679290,,,,nu
"$Zm8 10:45:00",$Zm5,18:30,2,terasa,"Horia Pavel",0784019161,,aniversare,,nu
"$Zm7 10:55:00",$Zm4,18:00,4,terasa,"Gabriela Tudor",0707666193,,,,nu
"$Zm6 10:25:00",$Zm3,09:30,2,interior,"Paul Ciobanu",0716630494,,,,nu
"$Zm6 10:34:00",$Zm3,09:30,2,interior,"Bogdan Stoica",0731234567,bogdan@example.com,,,da
"$Zm6 10:23:00",$Zm3,18:30,2,terasa,"Roxana Stan",0712310077,roxana@example.com,afaceri,"Întârziem poate 10 minute.",da
"$Zm5 10:42:00",$Zm2,09:30,2,interior,"Laura Nistor",0739332836,,afaceri,"Venim cu un cățel mic.",nu
"$Zm5 10:59:00",$Zm2,17:30,8,terasa,"Ștefan Ilie",0730955972,,aniversare,,nu
"$Zm5 10:15:00",$Zm2,19:30,3,terasa,"Ștefan Ilie",0791023740,,,"Venim cu un cățel mic.",nu
"$Zm4 10:27:00",$Zm1,17:30,2,terasa,"Vlad Șerban",0743646974,vlad@example.com,,,da
"$Zm3 10:38:00",$Zp0,18:30,4,terasa,"Gabriela Tudor",0730146730,gabriela@example.com,,,da
"$Zm2 10:27:00",$Zp1,09:00,2,interior,"Ana Popescu",0722123456,ana@example.com,,,da
"$Zm2 10:36:00",$Zp1,12:30,4,terasa,"Mihai Ionescu",0733111222,,afaceri,"O masă lângă priză, vă rog.",nu
"$Zm2 10:32:00",$Zp1,16:00,2,terasa,"Simona Ene",0711785025,simona@example.com,aniversare,"Venim cu un cățel mic.",nu
"$Zm2 10:37:00",$Zp1,18:00,6,interior,"Ioana Rădulescu",0744555666,ioana@example.com,aniversare,"Aducem noi tortul.",da
"$Zm2 10:28:00",$Zp1,19:00,1,interior,"Mara Neagu",0789290075,,,,nu
"$Zm1 10:25:00",$Zp2,10:15,1,interior,"Radu Marin",0755000111,,,,nu
"$Zm1 10:50:00",$Zp2,17:00,3,terasa,"<script>document.querySelector('h1').textContent='Titlu modificat'</script>",0766222333,,,,nu
"$Zm1 10:17:00",$Zp2,19:00,3,terasa,"Cătălin Preda",0709669091,catalin@example.com,,"Venim cu un cățel mic.",nu
"$Zm1 10:55:00",$Zp3,08:00,2,interior,"Elena Dumitru",0777888999,elena@example.com,,"Cu lapte vegetal, dacă se poate.",da
"$Zm1 10:51:00",$Zp3,13:00,5,terasa,"Andreea Constantin",0754293825,,aniversare,,nu
"$Zm1 10:23:00",$Zp3,18:30,1,terasa,"Roxana Stan",0733639532,roxana@example.com,,,nu
"$Zm1 10:49:00",$Zp3,19:30,2,interior,"Sorin Dinu",0781880491,sorin@example.com,,"Întârziem poate 10 minute.",nu
"$Zm1 10:39:00",$Zp4,17:30,1,terasa,"Diana Florea",0704954902,diana@example.com,,"Avem un cărucior pentru copil.",da
"$Zm1 10:12:00",$Zp4,18:00,5,terasa,"Dan Georgescu",0777436687,,afaceri,"O masă la geam, vă rog.",nu
"$Zm1 10:55:00",$Zp5,17:30,5,interior,"Dan Georgescu",0771851337,dan@example.com,,,da
"$Zm1 10:18:00",$Zp5,18:30,2,interior,"Vlad Șerban",0789263166,vlad@example.com,aniversare,,da
"$Zm1 10:49:00",$Zp5,18:30,2,terasa,"Bogdan Stoica",0731234567,bogdan@example.com,,,da
"$Zm1 10:59:00",$Zp6,19:00,3,terasa,"Marius Toma",0731133614,marius@example.com,,,da
"$Zm1 10:24:00",$Zp6,19:00,5,terasa,"Roxana Stan",0747031602,roxana@example.com,,,nu
"$Zm1 10:37:00",$Zp7,14:30,8,terasa,"Simona Ene",0788497368,simona@example.com,,"Venim cu un cățel mic.",da
"$Zm1 10:45:00",$Zp7,14:30,3,interior,"Alexandra Iordache",0791712187,alexandra@example.com,aniversare,,da
"$Zm1 10:18:00",$Zp7,19:00,3,interior,"Cristina Matei",0737884828,cristina@example.com,afaceri,"Avem un cărucior pentru copil.",nu
"$Zm1 10:39:00",$Zp8,18:00,8,terasa,"Laura Nistor",0755397179,laura@example.com,afaceri,"Avem un cărucior pentru copil.",nu
"$Zm1 10:23:00",$Zp8,18:30,1,terasa,"Roxana Stan",0778513690,,,,nu
"$Zm1 10:14:00",$Zp9,11:00,3,interior,"Marius Toma",0795333123,marius@example.com,,"Venim cu un cățel mic.",da
"$Zm1 10:23:00",$Zp9,13:00,4,interior,"Simona Ene",0736013955,simona@example.com,afaceri,,nu
"$Zm1 10:54:00",$Zp9,17:30,8,interior,"Roxana Stan",0789283838,roxana@example.com,afaceri,,da
"$Zm1 10:32:00",$Zp10,08:30,8,interior,"Simona Ene",0771156768,simona@example.com,,"O masă la geam, vă rog.",da
"$Zm1 10:57:00",$Zp10,09:30,2,terasa,"Sorin Dinu",0755639218,,,"Venim cu un cățel mic.",nu
"$Zm1 10:52:00",$Zp10,17:30,2,terasa,"Andreea Constantin",0708989723,andreea@example.com,,,nu
"$Zm1 10:54:00",$Zp11,18:00,4,terasa,"Marius Toma",0747105903,marius@example.com,,,nu
"$Zm1 10:47:00",$Zp11,19:30,2,interior,"Marius Toma",0744126258,,aniversare,"Venim cu un cățel mic.",nu
"$Zm1 10:50:00",$Zp12,09:30,8,interior,"Andreea Constantin",0714445888,andreea@example.com,afaceri,,nu
"$Zm1 10:13:00",$Zp12,19:30,2,terasa,"Cristina Matei",0768731690,cristina@example.com,,"Avem un cărucior pentru copil.",da
SFARSIT_FISIER
sudo chgrp -R www-data "$DATE"
chmod 770 "$DATE"
chmod 664 "$DATE/rezervari.csv"

echo "==> 4/6 Pregatesc baza de date"
if sudo mysql -N -e "SHOW DATABASES LIKE 'cafenea'" | grep -q cafenea; then
    COPIE="$HOME/cafenea-vechi-$(date +%H%M%S).sql"
    sudo mysqldump cafenea > "$COPIE"
    sudo mysql -e "DROP DATABASE cafenea"
    echo "    Exista deja baza cafenea. Am salvat-o in $COPIE si am sters-o"
fi
sudo cp "$DATE/rezervari.csv" /var/lib/mysql-files/rezervari.csv
sudo mysql <<'SFARSIT_SQL'
CREATE DATABASE cafenea;
USE cafenea;

CREATE TABLE produse (
    id INT AUTO_INCREMENT PRIMARY KEY,
    nume VARCHAR(100) NOT NULL,
    pret DECIMAL(6,2) NOT NULL,
    pret_mare DECIMAL(6,2) NULL,
    disponibil BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE rezervari (
    id INT AUTO_INCREMENT PRIMARY KEY,
    creata_la DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    data DATE NOT NULL,
    ora TIME NOT NULL,
    persoane TINYINT UNSIGNED NOT NULL,
    zona ENUM('interior', 'terasa') NOT NULL,
    nume VARCHAR(100) NOT NULL,
    telefon CHAR(10) NOT NULL,
    email VARCHAR(255) NULL,
    ocazie ENUM('aniversare', 'afaceri') NULL,
    mesaj VARCHAR(500) NULL,
    newsletter BOOLEAN NOT NULL DEFAULT FALSE
);

INSERT INTO produse (nume, pret, pret_mare) VALUES ('Espresso', 9, 12);

INSERT INTO produse (nume, pret, pret_mare) VALUES
    ('Cappuccino', 12, 15),
    ('Latte', 13, 16),
    ('Flat white', 14, NULL),
    ('Cheesecake cu vișine', 18, NULL),
    ('Brioșă cu afine', 11, NULL),
    ('Tartă cu lămâie', 16, NULL),
    ('Limonadă cu mentă', 14, NULL);

INSERT INTO rezervari (data, ora, persoane, zona, nume, telefon, email, ocazie, mesaj, newsletter)
VALUES ('2027-02-14', '19:00', 2, 'interior', 'Andrei Stan', '0721000111', 'andrei@example.com', 'aniversare', 'O masă la geam, vă rog.', TRUE);

INSERT INTO rezervari (data, ora, persoane, zona, nume, telefon)
VALUES ('2027-02-14', '12:30', 3, 'terasa', 'Maria Pop', '0745000222');

LOAD DATA INFILE '/var/lib/mysql-files/rezervari.csv'
INTO TABLE rezervari
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
(creata_la, data, ora, persoane, zona, nume, telefon, @email, @ocazie, @mesaj, @newsletter)
SET email = NULLIF(@email, ''),
    ocazie = NULLIF(@ocazie, ''),
    mesaj = NULLIF(@mesaj, ''),
    newsletter = (@newsletter = 'da');

-- Laboratorul 13
UPDATE produse SET pret = 10 WHERE id = 1;
UPDATE produse SET disponibil = FALSE WHERE id = 6;
DELETE FROM rezervari WHERE nume = 'Radu Marin';

CREATE TABLE categorii (
    id INT AUTO_INCREMENT PRIMARY KEY,
    nume VARCHAR(50) NOT NULL UNIQUE
);
INSERT INTO categorii (nume) VALUES ('Cafea'), ('Deserturi'), ('Băuturi reci');

ALTER TABLE produse ADD categorie_id INT NULL;
ALTER TABLE produse ADD CONSTRAINT fk_produse_categorie
    FOREIGN KEY (categorie_id) REFERENCES categorii (id) ON DELETE RESTRICT;

UPDATE produse SET categorie_id = 1 WHERE id IN (1, 2, 3, 4);
UPDATE produse SET categorie_id = 2 WHERE id IN (5, 6, 7);
UPDATE produse SET categorie_id = 3 WHERE id = 8;
INSERT INTO produse (nume, pret, categorie_id) VALUES ('Apă plată', 7, 3);

-- Laboratorul 14
CREATE INDEX idx_data ON rezervari (data);
CREATE USER IF NOT EXISTS 'boabe_app'@'localhost' IDENTIFIED BY 'Cafea-Buna-2026';
ALTER USER 'boabe_app'@'localhost' IDENTIFIED BY 'Cafea-Buna-2026';
GRANT SELECT, INSERT, UPDATE, DELETE ON cafenea.* TO 'boabe_app'@'localhost';

-- Laboratorul 15
UPDATE produse SET disponibil = TRUE WHERE id = 6;

-- Laboratorul 16
ALTER TABLE produse ADD descriere VARCHAR(500) NULL AFTER nume;

UPDATE produse SET descriere = 'Un shot dublu din cafeaua prăjită marțea, cu cremă groasă.' WHERE id = 1;
UPDATE produse SET descriere = 'Espresso, lapte spumat și puțină spumă deasupra.' WHERE id = 2;
UPDATE produse SET descriere = 'Cheesecake copt, cu vișine din grădina bunicii Ioanei.' WHERE id = 5;
UPDATE produse SET descriere = 'Lămâie, mentă proaspătă și apă minerală. Doar vara.' WHERE id = 8;

-- Laboratorul 18
CREATE TABLE utilizatori (
    id INT AUTO_INCREMENT PRIMARY KEY,
    nume_utilizator VARCHAR(50) NOT NULL UNIQUE,
    parola_hash VARCHAR(255) NOT NULL,
    creat_la DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);
INSERT INTO utilizatori (nume_utilizator, parola_hash) VALUES ('ioana', '$2y$10$H9RnTM.PZv19FlfkU1GKD.kTWhwEHCJFr7bAvAeO3sXQlrA5K1bym');
INSERT INTO utilizatori (nume_utilizator, parola_hash) VALUES ('mihai', '$2y$10$JTMeS20.C18sZ2eGhBnpFeHxR2ZbiJj3vPVMI8AyQf9R8OidHMGIu');
SFARSIT_SQL
echo "    Baza cafenea e pregatita"
sudo rm -f /var/lib/mysql-files/rezervari.csv

echo "==> 5/6 Configurez Nginx sa serveasca $SITE"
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

    location ^~ /parti/ {
        deny all;
    }

    location ~ \.php\$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass unix:/run/php/php$PHPV-fpm.sock;
    }
}
EOF
sudo nginx -t
sudo service nginx restart > /dev/null

echo "==> 6/6 Verific"
COD=$(curl -s -o /dev/null -w "%{http_code}" http://localhost/)
if [ "$COD" = "200" ] && sudo mysqladmin ping > /dev/null 2>&1; then
    echo "Gata! Serverul raspunde cu $COD, iar MySQL ruleaza."
    echo "Deschideti in browser: http://IP:PORT_SITE"
    echo "Fisierele site-ului sunt in: $SITE"
else
    echo "Serverul a raspuns cu $COD in loc de 200 sau MySQL nu ruleaza. Chemati profesorul."
    exit 1
fi
