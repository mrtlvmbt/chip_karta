# ChipKarta

**English** · [Srpski](README.sr.md) · [Русский](README.ru.md)

A native macOS reader for Serbian residence permits and ID cards. It shows the data and the photo stored on the chip and prints them on the familiar "Štampa podataka" form.

- Reads residence permits, foreigner ID cards and citizen ID cards (chip cards issued since 2014)
- Prints or saves the form as PDF, with Latin or Cyrillic labels
- Saves the photo as a file
- Interface in English, Serbian (Latin and Cyrillic) and Russian
- Needs no PIN, never writes to the card and makes no network connections

<p>
  <img src="docs/data-en.png" alt="App window with card data" width="54%" valign="top">
  <img src="docs/form.png" alt="Printed form" width="42%" valign="top">
</p>

<sub>Sample data, not a real person.</sub>

> [!NOTE]
> This is an early version, tested so far with one real residence permit. Foreigner and citizen ID cards are untested. Please report how it works with yours, but **do not attach printouts, photos or card data to issues**.

## Install

You need macOS 13 or later and a contact (PC/SC) smart card reader.

1. Download `ChipKarta.zip` from [Releases](../../releases) and unpack it.
2. Open the app. It is not notarized by Apple, so macOS will block the first launch: go to System Settings → Privacy & Security and choose **Open Anyway**.
3. Connect the reader and insert the card.

If the card can't be read, close other card programs and try again.

## Build

With Xcode or its Command Line Tools installed:

```bash
scripts/build.sh
open build/ChipKarta.app
```

`build/ChipKarta.app/Contents/MacOS/ChipKarta --demo` starts the app with sample data.

## Is the printout official?

No. This project is not affiliated with the Ministry of Interior of Serbia. The form shows what the chip contains, but an institution may insist on a printout from the official program.

## Credits

The card format and form layout come from [Baš Čelik](https://github.com/ubavic/bas-celik) by Nikola Ubavić. It also runs on Linux and Windows and reads vehicle and health cards.

[MIT license](LICENSE), [third-party notices](THIRD_PARTY_NOTICES.md).
