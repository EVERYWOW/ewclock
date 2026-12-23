# EW Clock

**A set clock for stages, studios, and film shoots.**

EW Clock turns an iPhone, iPad, or Mac into a large 24-hour clock you can read across the room. Place it in view of the stage or crew and get on with the production.

Built by the [EVERYWOW video production team](https://everywow.ch).

![EW Clock set clock running on an iPad in landscape orientation](docs/screenshots/ew-clock-ipad-landscape.png)

## For Video Productions

EW Clock grew from a simple need on stages and film sets: show the current time clearly without demanding attention.

- No frills. The app opens directly to the clock and has no settings to manage during a production.
- The screen stays awake while the clock is active.
- EW Clock has no advertising, tracking, analytics, or network access.
- Large white numerals on pure black stay easy to read from a distance.

Use it as a stage clock for speakers, a time display for panel discussions, a production clock during a livestream, or a set clock on a film shoot.

## iPhone in Landscape

![EW Clock stage clock running on an iPhone in landscape orientation](docs/screenshots/ew-clock-iphone-landscape.png)

## What You See

EW Clock shows the current local time in 24-hour format. Hours and minutes fill the first line, with seconds centered beneath them. Fixed-width digit slots stop the layout from shifting when the time changes.

A white bar along the top shows elapsed time in the current hour. A second bar along the bottom shows elapsed time in the current minute. Both move continuously, so you can judge the remaining time at a glance.

On iPhone and iPad, EW Clock supports portrait and landscape. On Mac, you can resize the window and drag it from anywhere inside. Move the pointer over the window to show the close, minimize, and zoom controls. They hide after two seconds of inactivity unless the pointer is over a control.

Tap or click the EVERYWOW logo to hide it. The time and progress bars stay visible. The logo returns when you quit and reopen the app.

## TestFlight

EW Clock is available by invitation to EVERYWOW’s internal testers on iPhone, iPad, and Mac. You can also [build it locally](#build-locally) from this repository.

## About EVERYWOW

EW Clock came out of the video production work at [EVERYWOW](https://everywow.ch). We’re a full-service communication and video agency. We prepare leaders and experts for the camera, run video productions and livestreams, and edit the finished videos.

Planning a corporate video, filmed event, livestream, or studio? Meet the [EVERYWOW video production team](https://everywow.ch).

## Build locally

EW Clock requires iOS, iPadOS, or macOS 26.0 or later.

Use a Mac with Xcode 26 or later and XcodeGen. Both scripts generate the Xcode project and sign local builds ad hoc, so you don’t need a development certificate.

To build and open the Mac app, run

```sh
./scripts/build_and_run.sh
```

To run unit tests and build for the iOS Simulator and Mac, run

```sh
./scripts/test.sh
```

## License

Except for the proprietary assets listed in [ASSET-LICENSE.md](ASSET-LICENSE.md), this repository is © 2026 EVERYWOW AG and licensed under the [GNU General Public License version 3](LICENSE), with the SPDX identifier `GPL-3.0-only`.

The EVERYWOW Display font, EVERYWOW logos, app icon, and branded images are not covered by the GNU General Public License. Replace them before redistributing the source or a modified build unless you have separate permission to use them.
