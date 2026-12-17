# Calibration Assistant

Our `Calibration Assistant.app` (`com.apple.Calibration-Assistant` 1.0, build 110): one 620 x 370 window titled with the display's name, a black disc with a vertical slider and a colour wheel with a white centre, the original's captions and menu titles (Edit has "Reset to Default", Command-R).  The controls move (the circles in the disc separate with the slider); the original applies the settings to the display hardware, ours has no driver for that, so nothing is applied.

    sh build.sh OUTDIR      # macOS

CI: `.github/workflows/calibrationassistant.yml` is build-only.
