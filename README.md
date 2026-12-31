# SN-11C

A macOS emulator of the Hewlett-Packard HP-11C Advanced Programmable Scientific calculator, written in SwiftUI.

![The SN-11C showing π](Screenshots/front.png)

SN-11C is an independent reimplementation, written from scratch from the HP-11C Owner's Handbook. It contains no HP ROM, firmware or other HP code, and it is not a product of, or affiliated with, Hewlett-Packard.

## What it does

- **Arithmetic.** RPN stack with LSTx, and true decimal arithmetic with a ten-digit mantissa and two-digit exponent, as on the real machine, rather than binary floating point. FIX, SCI and ENG display.
- **Functions.** Logarithms, powers, trigonometry in degrees, radians and grads, hyperbolics, polar and rectangular conversion, hours and degrees conversions, percentages, factorial and gamma, permutations and combinations, and random numbers.
- **Statistics.** Accumulation in R0 to R5, mean, standard deviation, linear regression, the linear estimate and the correlation coefficient.
- **Programming.** Keystroke programs with the 15 labels, GTO and GSB (direct and through the Index register), subroutines four deep, the eight conditional tests, two flags, DSE and ISG loops on the Index register, PSE and User mode. Programs can be edited, single-stepped and back-stepped.
- **Memory.** The real machine's automatic allocation: 63 program lines of its own, then one storage register given over for every seven lines more, from R.9 down to R0, to 203 lines, with the MEM display.
- **Display.** A seven-segment LCD drawn from the dimensions on the display's engineering drawing, with annunciators and the `running` flash.
- **Continuous memory.** The calculator's state is saved between launches.

## Requirements

- macOS 15 or later
- Xcode 16 or later to build

## Building

Open `SN11C.xcodeproj` in Xcode and run the `SN11C` scheme.

From the command line:

```bash
xcodebuild -project SN11C.xcodeproj -scheme SN11C -derivedDataPath build build
```

```bash
xcodebuild -project SN11C.xcodeproj -scheme SN11C -derivedDataPath build test
```

The built app is `build/Build/Products/Debug/SN-11C.app`.

## Using it

Click the keys as you would press them. The gold `f` and blue `g` keys select the gold legend above a key and the blue legend on its front face.

Keys can be held down, and holding matters as it does on the real machine:

- MEM and the mantissa display (CLEAR PREFIX) stay up for as long as the key is held.
- In Run mode, SST, R/S, GSB and the label keys show their display while held and act when released.
- In Program mode, SST and BST keep stepping through the program while held.

The window has no title bar:

- **Move it** by dragging the case.
- **Right-click** the case for About, Hide, Key Click and Quit. Key Click gives each key press a click; it is off until you turn it on.
- **Quit** with Cmd-Q or Cmd-W.
- **Turn it over** by clicking the `sn` badge to see the quick-reference label on the back. Click the back to turn it face up.

![The back of the SN-11C, with its quick-reference label](Screenshots/back.png)

### Keyboard

| Mac key | Calculator key |
|---|---|
| `0`–`9` | digit keys |
| Return | ENTER |
| Delete | ← |
| Space | R/S |
| `+` `-` `*` `/` | + − × ÷ |
| `.` | decimal point |
| `E` | EEX |
| `N` | CHS |
| `F` `G` | the f and g prefix keys |
| `S` `R` | STO and RCL |

A key held down on the keyboard behaves as it does when held with the mouse.

To show numbers as `1.234,50` rather than `1,234.50`, switch the calculator off, then hold ON down with the mouse, press `.` on the keyboard and keep it down, let go of ON, and let go of `.`. The same again switches back. To reset Continuous Memory, do the same with `-` in place of `.`: the display shows `Pr Error`. To light every segment and annunciator, as the self-test does, do the same with `*` (Shift with 8, or the keypad's) in place of `.`; any key clears it.

![The SN-11C showing its self-test display, with every segment and annunciator lit](Screenshots/self-test.png)

## Where it differs from the real machine

SN-11C has been compared with the HP-11C's own firmware, running in a simulator, over more than 170,000 key sequences of every kind, 8.9 million key presses, and agrees on every display and every digit. One case is known to differ and is kept out of those sequences; it is the first item below. Every worked example in the *HP-11C Owner's Handbook* is a test as well (`SN11CTests/OwnersHandbookTests.swift`), kept in the handbook's order: 79 examples and 986 displays, from the first page's arithmetic to Part III's applications programs, Submarine Hunt among them, and the appendices' error conditions. SN-11C gives the displays the handbook prints for all of them, and so does the firmware. So is every program in the *HP-11C Solutions Handbook*: all 38, from Coordinate Transformations to Field Angle Traverse, each keyed in from the handbook's listing, 3,216 program lines whose displays are checked as they go in, and then run on the handbook's examples, another 537 displays. SN-11C and the firmware agree on every one, and the dozen or so places where the handbook's own print is off are noted beside the step concerned. Those listings are HP's programs, so that test file is kept out of this repository. Another 6,628 sequences are recorded in `SN11CTests/Fixtures` and replayed on every test run, with no need for the firmware; they hold only keys and the displays that resulted.

What is left out or unchecked:

- After `GTO .` and two of its three digits, g and then a key of the number pad sends the HP-11C's firmware wrong: nothing happens, g stays lit, and the next key is read as some other instruction (a 9 as STO 9, for one). SN-11C drops the unfinished GTO and does the blue function, as the firmware itself does after one digit or none. This is the one difference from the firmware that is known.
- ON × shows what the self-test ends on, every segment and annunciator lit, without testing anything. The keyboard test (ON ÷) and the low-battery indicator are left out.
- A key pressed while a program runs was compared at 240 moments in eight programs, with eleven things done next at each, a second stop among them. All 2,640 cases agree, and the two stop before the same program lines.
- The label on the back follows photographs of a real HP-11C's, with our own mark in place of HP's and a credit where the real one has its FCC notice.
- None of it has been tried against a real HP-11C, only against its firmware.

## Layout

| Path | Contents |
|---|---|
| `SN11C/Calculator*.swift`, `Operation.swift` | The calculator engine: keys, stack, functions, programs. |
| `SN11C/Firmware.swift` | The HP-11C's own methods for its functions, to thirteen digits. |
| `SN11C/DecimalFloat.swift`, `Extended.swift`, `DoubleDouble.swift` | Arithmetic. |
| `SN11C/*View.swift`, `KeyLayout.swift` | The calculator's face, keys, display and back. |
| `SN11CTests` | `CalculatorTests`, whose expected displays were each checked against the firmware; `OwnersHandbookTests`, the handbook's worked examples in book order; `FirmwareTests`, which replays the firmware recordings in `Fixtures`; and `AppTests`, for the table of keys, the Mac keyboard shortcuts, the key click and what is kept between launches. |
| `Tools` | Scripts that render the app icon and these screenshots. |
| `build-release.sh` | Builds a signed copy for testing on another Mac without publishing. |
| `SN11C/CheckForUpdatesView.swift` | The Check for Updates menu item, backed by Sparkle. It stays off until SN-11C has its own update key. |
| `release.sh` | Builds, signs, notarizes and publishes a release. It needs a download host, which is not set up yet. |
| `packaging/` | The disk image background, volume icon renderer and release-notes stylesheet. |
| `ReleaseNotes/` | One file of release notes per version. |

## License

Licensed under either of the [MIT License](LICENSE-MIT) or the [Apache License, Version 2.0](LICENSE-APACHE), at your option.
