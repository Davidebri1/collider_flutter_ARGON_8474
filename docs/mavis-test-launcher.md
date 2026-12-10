# The device test launcher

One command starts Collider on a target and drops you on the screen you want to test.

The launcher lives at:

    tools\mavis_test_launcher.ps1     the launcher
    tools\mavis_test_launcher.cmd     the same thing, double-click friendly

Everything it needs is already on the machine. There is nothing to install and
nothing to configure: Flutter is the only requirement.

## The one command

    tools\mavis_test_launcher.cmd list

It prints every target this machine can really run, marks the ones it cannot
run and says why, and ends with the ids you can pass to \`run\`.

    == Targets on this machine ==
      BLOCKED windows            desktop           BLOCKED: no Visual Studio C++ toolchain...
      READY   chrome             web               Chrome (web) Google Chrome 158.0.8127.108
      READY   edge               web               Edge (web) Microsoft Edge 158.0.4370.45
      BLOCKED android emulator  android emulator  BLOCKED: no Android SDK found...
      BLOCKED ios simulator      iOS simulator     BLOCKED: an iOS simulator needs macOS with Xcode...
      BLOCKED android device     android device    BLOCKED: no Android device over USB...

    Launch one with:  run <id>   (ready: chrome, edge)

## Launching

    tools\mavis_test_launcher.cmd run chrome
    tools\mavis_test_launcher.cmd run edge --screen market
    tools\mavis_test_launcher.cmd run chrome --screen smartgen --size phone

It prints the device it launched, the URL and port it landed on, the screen it
opened, where the log is, and every error it saw:

      Device:   Chrome (web)  (chrome)
      URL:      http://127.0.0.1:8474/?drawer=smartgen
      Port:     8474
      Screen:   smartgen (Smart Gen workspace)
      Viewport: 405x874
      Shot:     ...\artifacts\launcher-shots\chrome-smartgen-<stamp>.png
      Console problems: 0
      Flutter errors: 0
      Log:      ...\artifacts\launcher-logs\chrome-<stamp>.log

On a web target the launcher serves the app itself and opens the browser at the
right size, so it can read the browser console and save a screenshot of what
actually rendered. On a native target it runs \`flutter run -d <device>\` and the
app opens in its own window.

## Screens

Every screen can be opened directly, without walking there by hand:

    tools\mavis_test_launcher.cmd screens

    home        resting canvas
    smartgen    Smart Gen workspace
    market      Discover Market
    themes      Theme Gallery
    premium     Premium Theme Market
    files       Files
    music       Music (opens Files then Music)
    documents   Documents
    consensus   Consensus scene
    settings    Settings overlay
    apps        Apps platter
    history     History overlay
    upgrade     Upgrade overlay
    browser     In-app browser
    split       Split view control room

On the web the screen arrives in the URL (\`?drawer=market\`). On a native build
the launcher passes \`--dart-define=COLLIDER_SCREEN=market\`, and
\`lib/main.dart\` reads the same name, so both paths land on the same screen.

## Options

    --screen <name>   open a screen directly (see \`screens\`)
    --size <size>     phone (405x874), tablet (834x1112), desktop (1440x900), or WxH
    --port <number>   the port the web build is served on (default 8474)
    --cdpport <n>     the DevTools port the browser opens on (default 9222)
    --nobrowser       serve the web build but do not open a browser
    --keepopen        print the command that stops the app

## Stopping

    tools\mavis_test_launcher.cmd stop

It stops the app and the browser the launcher started. Run it before a second
launch: a running `flutter run` holds the build lock, and the next launch
waits on it with "Waiting for connection from debug service".

## What the launcher writes

    artifacts\launcher-logs\    the flutter run log of every launch
    artifacts\launcher-shots\   a screenshot of what rendered

Both are throwaway byproducts. The repo does not track them.

## What is on this machine

Right now only the web targets can launch:

- Chrome and Edge run. They are the two ready targets.
- Windows desktop is listed by Flutter but cannot build: Visual Studio is not
  installed, and Flutter needs its C++ toolchain to produce a Windows binary.
  The launcher says so rather than pretending.
- No Android SDK and no AVD images, so there is no emulator and no attached
  device.
- No iOS simulator: that needs macOS with Xcode.

## Why it is built this way

The app already reads its start surface from the URL, so the web path needed no
product change. Native builds cannot see a URL, so \`lib/main.dart\` also reads
\`COLLIDER_SCREEN\` from a dart-define, through one helper
(\`_openSurfaceByName\`) that both paths share. That keeps the two paths from
drifting apart.
