# Tyler

Build the command-line tiler:

```sh
./build.sh
```

This creates both the Shortcuts-friendly executable `build/tyler` and the app
bundle `build/Tyler.app`:

```sh
./build/tyler --orient L --cycle '[0.2,0.5,1]'
./build/Tyler.app/Contents/MacOS/Tyler --orient L --cycle '[0.2,0.5,1]'
./build/Tyler.app/Contents/MacOS/Tyler --orient M --cycle 0.2,0.5,1
./build/Tyler.app/Contents/MacOS/Tyler --orient R --cycle '[0.25,0.5,0.75,1]'
```

Tyler uses the active window and Accessibility permissions. The cycle values are
fractions of the width of the screen containing that window.
