# pneukarnik-web

Nový web [pneukarnik.cz](https://pneukarnik.cz) (Pneuservis a autoservis Jan Kárník): vlastní WordPress šablona a rezervační plugin.

- Zadání: `docs/zadani.md`, spec a tickety v GitHub Issues (#1).
- Pojmy: `CONTEXT.md`. Rozhodnutí: `docs/adr/`.
- Revize převzatého pluginu: `docs/revize-pluginu.md`.
- Přepnutí ze starého webu a jeho zkouška nad zálohou (`make zkouska`): `docs/prepnuti.md`.

## Nasazení

`make deploy` nahraje šablonu a plugin na ostrý web (FTPS, heslo se vyžádá). Jen z čistého `main` po `make check`. Databáze ani `wp-content/uploads` se nemění. Při změně CSS šablony zvyš `Version` v `wp-content/themes/pneukarnik/style.css`, jinak prohlížeče drží staré.

## Struktura

```
wp-content/themes/pneukarnik/           šablona (ADR 0001)
wp-content/plugins/pneukarnik-booking/  rezervace: model, REST API, administrace
tests/phpunit/                          testy pluginu přes REST (WP test suite)
tests/e2e/                              kouřové testy v prohlížeči (Playwright)
docker/                                 lokální prostředí
```

## Lokální vývoj

Potřebuješ Docker s Compose v2, `make` a Node.js ≥ 20 (pro Playwright).

```sh
make up      # spustí WordPress se šablonou a pluginem
```

- Web: http://localhost:8080
- Administrace: http://localhost:8080/wp-admin (`admin` / `admin`)
- Pošta: http://localhost:8025 (Mailpit). Všechny e‑maily lokálního webu končí tady, nikam ven neodejdou. Jiný port: `MAILPIT_PORT=8026`.
- Jiný port: `make up WP_PORT=8081` (stejný port pak předávej i testům)

Šablona a plugin jsou do kontejneru připojené přímo z repa, změny se projeví hned.
`make up` jde spustit opakovaně, nastavení jen dorovná.

Další příkazy jsou v `make help`:

| Příkaz | Co dělá |
|---|---|
| `make down` | zastaví kontejnery, data zůstanou |
| `make reset` | smaže i data lokálního webu |
| `make wp ARGS="plugin list"` | WP‑CLI nad lokálním webem |
| `make logs` | logy WordPressu |

## Testy a lint

```sh
make check   # lint + všechny testy
```

| Příkaz | Co dělá |
|---|---|
| `make test-php` | PHPUnit nad REST API pluginu. Jeden soubor: `make test-php ARGS="--filter ClockTest"` |
| `make test-e2e` | Playwright proti lokálnímu webu (sám spustí `make up`) |
| `make test` | obojí |
| `make lint` | PHPCS (WordPress Coding Standards), PHPStan level 5, kontrola typů TypeScriptu |
| `make fix` | automatické opravy formátování (PHPCBF) |

PHP nástroje běží v kontejneru `tools` (stejné PHP 8.3 a WordPress 7.1 jako web). Testy PHPUnit používají samostatnou databázi `wordpress_test`.
Playwright běží na hostiteli, prohlížeč Chromium si při prvním spuštění stáhne sám.

### Jak psát testy

- **Hlavní vstup je REST API pluginu.** Testy dědí z `Pneukarnik_REST_Test_Case` a volají `$this->rest( 'GET', '/slots', [...] )`. Netestují interní třídy, aby refaktoring vnitřku nic neshodil.
- **Čas** se nastavuje přes `Pneukarnik_Clock::freeze( '2027-03-01 08:30' )`. Řetězec je místní čas v Europe/Prague. Nikdy nespoléhej na skutečné datum. Po každém testu se hodiny vrací automaticky.
- **Prohlížeč** jen na kouřové testy: vykreslení stránek, jedna celá rezervace, přesměrování. Obsah vytvořený testy má v názvu prefix `E2E ` a po běhu ho smaže `tests/e2e/global-teardown.ts`.
- **Nastavení webu** (kontakty, Pohotovost …) mění Playwright přes WP‑CLI (`tests/e2e/support/wp.ts`), ne formulářem Nastavení: ten ukládá i Pracovní dobu a Sezóny, které souběžně nastavují jiné testy. Změněné volby test na konci vrátí.
- **E‑maily** v PHPUnit zachytí `$this->capture_mails()` (háček `phpmailer_init`, vidí HTML i textovou alternativu) a přečte `$this->mail_to( $adresa )`. Playwright je čte z Mailpitu (`tests/e2e/support/mailpit.ts`).
