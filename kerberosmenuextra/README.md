# KerberosMenuExtra

Our `KerberosMenuExtra.app` (`com.apple.KerberosMenuExtra`, Support folder of `AppSSOKerberos.framework`): the key in the menu bar for Kerberos single sign-on.

    sh build.sh OUTDIR     # macOS
    KerberosMenuExtra --selftest

Measured on the Mac VM (no realm set up): one status item with the grey key, menu "Not signed in" and "Network not available" (greyed), a separator, "Sign In" (nothing visible happens).  Ours is the same, equal on screen.  The key pictures (`greyKeyTemplate.tiff`, `blackKeyTemplate.tiff`) and the texts (`Localizable.loctable`) are read from the original's bundle at run time.

Not verified: the signed-in state (ours shows "Signed in as <principal>" from `klist` and the black key; the original adds lines we did not see), what Sign In does with a realm, "Network available".  On pearOS the key falls back to a plain glyph when the Apple bundle is missing.  CI: `.github/workflows/menuextras.yml`.
