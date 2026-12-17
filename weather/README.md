# Weather

Our `/System/Applications/Weather.app` (`com.apple.weather`, 6.0): the dark 1048 x 640 window: sidebar panel with the search field and a card for each location, the main view (name, temperature, condition, high/low, hourly strip, 10-day list, precipitation map, panels UV Index, Sunrise, Wind, Precipitation, Feels Like, Moon, Visibility, Humidity, Pressure, Averages), the Sidebar button, the original's menu bar titles (View: Fahrenheit / Celsius, maps, zoom).

    sh build.sh OUTDIR     # macOS
    Weather --selftest

Positions are those the original's accessibility tree reports (sidebar cards 252 x 96, panels 145 x 145, hourly 654 x 145, 10-day 305 x 465). The original is a Mac Catalyst (UIKit) program; ours is plain AppKit.

Needs services we do not have: forecasts and weather maps come from Apple's WeatherKit (credentials and entitlements), so every value shows `--` and the map says it cannot be displayed. Locations are kept in the preferences under our own key `LocationNames` (the original's store is not decoded yet); the card names are typed in the search field.

Differences seen: the main area has a light band under the title bar (the system's scroll edge effect), the card gradients are flat, no weather backgrounds, no Settings window, no location services.

CI: `.github/workflows/weather.yml` is build-only and waits for a hosted macOS runner.
