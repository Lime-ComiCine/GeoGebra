# GeoGebra custom build

This repository contains an adapted version of the source code for
[GeoGebra](https://www.geogebra.org)'s math apps. The original project is
developed separately and mirrored to GitHub.

Please read https://www.geogebra.org/license about GeoGebra's
licensing.

## Adaptations

- Light and dark themes use revised colors and styles for the application
  header, menus, dialogs, inputs, toolbars, keyboard, algebra view, spreadsheet,
  and other components. Dark mode also applies color inversion and hue rotation
  to the graphics and spreadsheet canvases and selected icons.
- The theme initially follows the system preference. The header theme button
  switches between light and dark and saves the choice in local storage; a saved
  choice takes precedence over subsequent system changes. The button appears
  where the application header is shown.
- The custom icon is defined in `GeoGebra.icon`; `build-icon.sh` generates
  macOS icon and asset catalog files for the packaged application.
- Menu and interface source changes include revised Mebis menu items and menu
  icons, login handling, and dropdown keyboard focus and accessibility markup.
  Compared with the original base revision, the source also removes the
  dedicated accessibility analytics context and its associated login, save,
  share, assign, and profile event calls. Other analytics may still remain.
- The macOS packaging script combines the compiled web resources with an
  installed GeoGebra Calculator Suite Electron application. It injects the
  platform script, installs the custom icon, sets the display name to GeoGebra,
  uses a separate development bundle identifier, and signs the result ad hoc.
  Its menu normalization aims to restore native Command-Q and Command-W
  behavior while retaining the existing unsaved-changes close handling.

The comparison above uses the original base revision
`4f7f9e158d075bb1af61be6825a8f01e41e155ba`; it is not a comparison against
the current upstream release.

## Custom macOS build

Compile the web resources with `./gradlew -p source/web :web:gwtCompile`, then
run `./build-macos-app.sh`. The script uses the installed GeoGebra Calculator
Suite as its template, replaces the app in `/Applications`, and saves a copy
under `build/GeoGebra.app`. It can quit a running Calculator Suite before
installation and refreshes the Dock and Launch Services. Set
`GEOGEBRA_OFFICIAL_APP` to use a different template path. Building the icon
requires Xcode and Icon Composer. The patch files in `patches/` are included
in the repository; the current packaging script calls `normalize_menu.pl`.

## Running the web version
To start the web version from command line, run

```
./gradlew -p source/web :web:run
```

This will start a development server on your machine where you can test the app. 
If you need to access the server from other devices, you can specify a binding address

```
./gradlew -p source/web :web:run -Pgbind=A.B.C.D
```

where `A.B.C.D` is your IP address. 
Then you can access the dev server through `http://A.B.C.D:8888`.
You can also run `./gradlew :web:tasks` to list other options.

## Running the desktop version (Classic 5)
To start the desktop version from command line, run

```
./gradlew -p source/desktop :desktop:run
```
You can also run `./gradlew -p source/desktop :desktop:tasks` to list other options.

## Setup the development environment

* Open IntelliJ. If you don't have IntelliJ on your computer yet,
you can download and install it from [here](https://www.jetbrains.com/idea/download)
* In the menu select File / New / Project from Version Control / Git
* In the new window add the following path: `https://github.com/Lime-ComiCine/GeoGebra.git`
* Click on ‘Checkout’, select your preferred destination folder, select Java 1.8 as the SDK, 
click on OK and wait…
* After the project is checked out, select the root folder of the project, 
open the Run Anything tool (Double ^ on Mac) and run the following command: 
`./gradlew -p source/web :web:run`
* After a minute or two the GWT UI will appear
* After the Startup URLs are loaded on the UI, select the app that you wish start. For example, 
if you select `graphing.html` and click on Launch Default Browser 
then the Graphing Calculator app with the newest features 
will load and start in your default browser 
