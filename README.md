<p align="center">
  <img src="docs/icon.png" width="128" alt="Abuzz icon: a humming loudspeaker">
</p>

<h1 align="center">Abuzz</h1>

<p align="center">
  <a href="https://github.com/kern/abuzz/actions/workflows/ci.yml"><img src="https://github.com/kern/abuzz/actions/workflows/ci.yml/badge.svg" alt="CI status"></a>
</p>

<p align="center">
  A menu bar switch that keeps your speakers from falling asleep.
</p>

<p align="center">
  <img src="docs/panel.png" width="362" alt="Abuzz's panel, with a switch, a speaker menu and a level slider">
</p>

Many soundbars and powered speakers switch themselves off when it's quiet, then miss the start of the next sound. Abuzz plays a very low, quiet tone that keeps them on.

It was made for a [Polk MagniFi Mini AX](https://www.polkaudio.com/en-us/product/sound-bars/magnifi-mini-ax/300410-01-00-101.html) soundbar, but you can choose any of your Mac's sound outputs.

- **Hard to hear.** The tone is 20 Hz, at the bottom edge of human hearing, and it fades in and out without clicks.
- **Only the speakers you choose.** Switch to headphones and the tone stops at once. Switch back and it resumes.
- **Lets your Mac sleep.** Playing audio normally keeps a Mac awake. Abuzz opts out of that.
- **Private.** It never uses the microphone or the network.
- **Stays out of the way.** Menu bar only, with no Dock icon.

## Install

Requires macOS 14 or later and the Xcode Command Line Tools (`xcode-select --install`).

```sh
git clone https://github.com/kern/abuzz.git
cd abuzz
make install
```

This builds Abuzz, copies it to `/Applications` and opens it. Choose your speakers in the panel, and make them your Mac's sound output.

## Use

| Action | Result |
| --- | --- |
| Click the speaker | Switch the tone on or off |
| Right-click or Control-click | Open the panel |

The icon is solid and buzzing while the tone plays. An outline with a small dot means Abuzz is on but waiting for your speakers, and a plain outline means it's off.

The panel has three settings:

- **Speakers:** the tone plays only while these are your Mac's sound output. Abuzz remembers them when they're disconnected.
- **Tone level** starts at -35 dB. Use the lowest level that keeps your speakers on.
- **Open at login** starts Abuzz when you log in. It comes back on if it was on when it last quit.

> [!NOTE]
> Some speakers turn 20 Hz into a hum or buzz you can hear. If yours do, lower the level.

## How it works

| Situation | What Abuzz does |
| --- | --- |
| Your speakers are the output | Plays a 20 Hz sine wave through them, fading in over two seconds |
| Sound goes somewhere else | Stops at once. The tone is tied to your speakers, so it never follows the output |
| Speakers reconnect | Recognizes them by the ID macOS keeps for each device, not by name |
| Mac goes to sleep | Stops, and checks the output again on waking |
| Switched off, or quit | Fades out, then closes the audio output |

Abuzz was inspired by [volume20Hz](https://github.com/david4price/volume20Hz).

## Troubleshooting

**The speakers still switch off.** Raise the level a little at a time. Your Mac's volume and mute affect the tone too, so check that the volume isn't at zero. Some speakers filter out sound this low, and Abuzz can't keep those on.

**The icon shows a dot.** Your chosen speakers aren't the Mac's sound output. Open the panel to see where sound is going, and change it in **System Settings > Sound**.

**See which speakers Abuzz can find.** This lists them, with `*` beside the current output:

```sh
/Applications/Abuzz.app/Contents/MacOS/Abuzz --diagnose
```

## Uninstall

Turn off **Open at login** first, then run `make uninstall`.

## Development

```sh
make         # build build/Abuzz.app
make test    # run the tests, using pretend speakers
make clean   # remove build output
```

| File | Purpose |
| --- | --- |
| `Sources/AbuzzApp.swift` | Menu bar item and panel |
| `Sources/AbuzzModel.swift` | Ties the switch, speakers and tone together |
| `Sources/Policy.swift` | Decides whether the tone should play |
| `Sources/Speakers.swift` | Finds speakers and the current output |
| `Sources/Tone.swift` | Generates the tone and its fades |
| `Sources/TonePlayer.swift` | Plays it through the chosen speakers |
| `Sources/ToneControl.c` | Passes volume changes to the audio thread |
| `Sources/PanelView.swift` | The panel |
| `Sources/SpeakerIcon.swift` | Menu bar and app icon artwork |
| `scripts/make-icon/main.swift` | Generates the app icon |

## See also

Abuzz is one of four menu bar apps made for [@kern](https://github.com/kern)'s home desk setup. They look and work alike:

| App | What it does |
| --- | --- |
| [Awake](https://github.com/kern/awake) | Keeps your MacBook running, even with the lid closed |
| [Alight](https://github.com/kern/alight) | Turns Elgato lights on when your camera does |
| [Assort](https://github.com/kern/assort) | Sorts your Desktop, Downloads and screenshots into topic folders |

The rest of the setup is in [@kern's dotfiles](https://github.com/kern/dotfiles).

## License

[Apache License 2.0](LICENSE)
