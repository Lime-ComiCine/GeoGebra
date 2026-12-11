# Welcome to GeoGebra!


This repository contains source code of [GeoGebra](https://www.geogebra.org)'s math apps.
It is available on a private GitLab instance and mirrored to GitHub.

Please read https://www.geogebra.org/license about GeoGebra's
licensing.

## Custom macOS build

This adaptation of GeoGebra includes:

- A dark interface with revised colors and styling across the application.
- A custom GeoGebra icon and scripts for compiling the macOS icon assets.
- Changes to menus, dialogs, headers, and other interface components.
- A macOS packaging script that combines the local web build with the official
  Electron application and adjusts its native menu behavior.

Compile the web resources with `./gradlew -p source/web :web:gwtCompile`, then
run `./build-macos-app.sh`. The script uses the installed GeoGebra Calculator
Suite as its template, replaces the app in `/Applications`, and saves a copy
under `build/GeoGebra.app`. Set `GEOGEBRA_OFFICIAL_APP` to use a different
template path. Building the icon requires Xcode and Icon Composer.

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
* In the new window add the following path: `https://git.geogebra.org/ggb/geogebra.git`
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
