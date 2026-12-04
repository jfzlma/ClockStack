# ClockStack

A small macOS menu bar app that shows the time in other time zones, right next to your Mac's own clock.

- Pick any number of clocks and any time zones. Search by city, zone or abbreviation ("Mumbai", "Tokyo", "PST", "UTC").
- Choose which clocks appear in the menu bar. All of them are listed in the drop-down, with the date and the offset from your time.
- The **stacked** layout puts each name above its time in small type, so several clocks fit beside a MacBook notch.
- 12- or 24-hour time, optional seconds, and a `+1` / `−1` marker when a clock is on a different day.
- Rename and reorder clocks, and open the app at login.

No network access, no permissions, no data collection.

## Requirements

macOS 13 Ventura or later, on Apple silicon or Intel.

## Build

You need Xcode (or its command line tools) installed.

```bash
git clone https://github.com/jfzlma/ClockStack.git
cd ClockStack
./build.sh
```

This builds a universal app at `dist/ClockStack.app`. Copy it to `/Applications` and open it.

The app is signed only for the Mac that built it and is not notarized by Apple. A copy downloaded from someone else will be blocked at first: right-click it, choose **Open**, then confirm.

Run the tests with:

```bash
swift test
```

## Using it

Click the clocks in the menu bar and choose **Settings…**. Opening the app again while it runs also opens Settings.

If the clocks don't appear, macOS has hidden them because the menu bar is full: on a Mac with a notch, status items that don't fit to its right are hidden. Turn on the stacked layout, turn off names, show fewer clocks, or quit other menu bar apps. Hold Command and drag menu bar icons to reorder them.

## License

[MIT](LICENSE)
