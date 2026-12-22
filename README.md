# Scrapy ✂️

A scrapbook collage for your Garmin watch. Every digit is cut out of its own scrap of paper and stuck down with washi tape, paperclips and doodles. Raise your wrist and you get a new collage.

Free, no ads, no tracking.

<p>
  <img src="store/v0.1.2/screen1-classic.jpg" width="200" alt="Classic theme">
  <img src="store/v0.1.2/screen3-paper.jpg" width="200" alt="Paper theme">
  <img src="store/v0.1.2/screen5-corkboard.jpg" width="200" alt="Corkboard theme">
  <img src="store/v0.1.2/screen7-neon-sticky-note.jpg" width="200" alt="Neon palette with sticky note">
</p>

## Features

- **Paper scraps:** torn paper, notebook, graph, polka dots, stripes, newsprint, with tape, clips, pins, staples and 12 hand-drawn doodles
- **Calm reshuffle:** a new design each time the watch wakes. It stays still while you look at it, so it's easy on the battery
- **Look:** 6 themes (Classic, Pure AMOLED, Paper, Kraft, Corkboard, Midnight) and 4 palettes (Kraft, Pastel, Mono, Neon)
- **Data:** 4 fields plus an optional sticky note, from 17 options: steps, heart rate, calories, battery, distance, floors, active minutes, step goal, notifications, Body Battery, stress, temperature, respiration, altitude, seconds, phone connection, alarms
- **Settings:** 12/24 h, paper style, digit font, tilt, doodle amount, date format and label style, shuffle mode
- **Always-on:** dim, shifting digits on AMOLED watches to protect the screen

All the art is drawn in code. There are no image assets apart from the launcher icon.

## Supported watches

24 round watches, from Connect IQ 3.0 upwards:

| Series | Models |
|---|---|
| Forerunner | 165, 170, 255, 255S, 265, 265S, 570 (42/47 mm), 965, 970 |
| fēnix / epix | fēnix 7 Pro, fēnix E, fēnix Chronos, epix Pro (Gen 2) 42 mm |
| Instinct | Instinct 3 AMOLED 45/50 mm |
| vívoactive | 3 (all versions), 4, 4S, 5, 6 |

Is your watch missing? Open an issue, or add it yourself (see below).

## Build it yourself

You need the [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) and a developer key.

```bash
# run in the simulator
monkeyc -d fr265 -f monkey.jungle -o bin/scrapy.prg -y path/to/developer_key.der
monkeydo bin/scrapy.prg fr265

# store package for all watches
monkeyc -e -r -f monkey.jungle -o dist/Scrapy.iq -y path/to/developer_key.der
```

### Project layout

```
source/ScrapyView.mc        layout, data fields, caching, settings
source/Scrap.mc             paper scraps, digits, tape/clips, doodles, icons, date labels
resources/                  settings, strings, palettes (jsonData)
resources-round-WxH/fonts/  bitmap digit fonts per screen size
tools/mkfont.swift          generates those fonts from a TTF (macOS)
```

### Adding a watch

1. Download it in the SDK Manager and add `<iq:product id="..."/>` to `manifest.xml`.
2. If it has a new screen size, generate fonts for it:

   ```bash
   swift tools/mkfont.swift tools/fonts/Pridi-Regular.ttf <digitHeightPx> resources-round-WxH/fonts/dig_serif
   ```

   Repeat for the other three faces, then copy `fonts.xml` from an existing folder. A digit height of about 18.5% of the screen width works well.
3. Check it in the simulator. Everything should stay inside the round edge.

## Contributing

Ideas, bug reports and pull requests are welcome: new doodles, paper styles, themes, data fields or watches. Please keep the art original and drawn in code.

## Credits

- Digit fonts are generated from [Pridi](https://fonts.google.com/specimen/Pridi) (SIL Open Font License 1.1), and [Roboto](https://fonts.google.com/specimen/Roboto), [Roboto Condensed](https://fonts.google.com/specimen/Roboto+Condensed) and [Kosugi](https://fonts.google.com/specimen/Kosugi) (Apache License 2.0). See [tools/fonts/README.md](tools/fonts/README.md).
- Built with a lot of help from [Claude](https://claude.com/claude-code).

## License

[MIT](LICENSE). The bundled fonts keep their own licenses (SIL OFL 1.1 and Apache 2.0, see [tools/fonts/README.md](tools/fonts/README.md)).
