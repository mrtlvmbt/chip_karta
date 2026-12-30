# ChipKarta

[English](README.md) · **Srpski** · [Русский](README.ru.md)

Program za macOS koji čita srpske dozvole boravka i lične karte. Prikazuje podatke i fotografiju sa čipa i štampa ih na poznatom obrascu „Štampa podataka“.

- Čita dozvole boravka, lične karte za strance i lične karte državljana (kartice sa čipom izdate od 2014.)
- Štampa obrazac ili ga čuva kao PDF, sa latiničnim ili ćiriličnim oznakama
- Čuva fotografiju kao datoteku
- Interfejs na engleskom, srpskom (latinica i ćirilica) i ruskom
- Ne traži PIN, ništa ne upisuje na karticu i ne povezuje se na internet

<p>
  <img src="docs/data-sr-Latn.png" alt="Prikaz podataka sa kartice" width="54%" valign="top">
  <img src="docs/form.png" alt="Odštampani obrazac" width="42%" valign="top">
</p>

<sub>Primer podataka, ne stvarna osoba.</sub>

> [!NOTE]
> Ovo je rana verzija, za sada isprobana sa jednom pravom dozvolom boravka. Lične karte za strance i državljane nisu isprobane. Javite kako radi sa vašom, ali **ne prilažite odštampane obrasce, fotografije ni podatke sa kartice**.

## Instalacija

Potrebni su macOS 13 ili noviji i kontaktni (PC/SC) čitač kartica.

1. Preuzmite `ChipKarta.zip` sa stranice [Releases](../../releases) i raspakujte ga.
2. Otvorite program. Apple ga nije overio, pa će macOS blokirati prvo pokretanje: otvorite System Settings → Privacy & Security i izaberite **Open Anyway**.
3. Priključite čitač i ubacite karticu.

Ako čitanje ne uspe, zatvorite druge programe za kartice i pokušajte ponovo.

## Prevođenje izvornog koda

Potreban je Xcode ili Command Line Tools:

```bash
scripts/build.sh
open build/ChipKarta.app
```

## Da li je odštampani obrazac zvaničan?

Nije. Projekat nije povezan sa MUP-om Srbije. Obrazac prikazuje sadržaj čipa, ali ustanova može da traži obrazac odštampan iz zvaničnog programa.

## Zahvalnost

Format kartice i izgled obrasca preuzeti su iz programa [Baš Čelik](https://github.com/ubavic/bas-celik) Nikole Ubavića. On radi i na Linuxu i Windowsu i čita saobraćajne dozvole i zdravstvene knjižice.

[Licenca MIT](LICENSE), [napomene o tuđem kodu](THIRD_PARTY_NOTICES.md).
