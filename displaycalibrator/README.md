# Display Calibrator

Our `Display Calibrator.app` (`com.apple.ColorSyncCalibrator` 4.19): the 620 x 455 "Display Calibrator Assistant" window with the step list and the Introduction pane, measured on the Mac VM; the artwork is our own and the paragraph is our wording.  Go Back / Continue: Continue is disabled, because the later panes (display adjustment, gamma, white point, profile name, profile building) are not written: they need measurements of the display.

    sh build.sh OUTDIR      # macOS

CI: `.github/workflows/displaycalibrator.yml` is build-only.
