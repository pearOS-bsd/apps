# Input method containers

Our versions of the nine container applications in `/System/Library/Input Methods` that have a window: KoreanIM, SCIM, TCIM, TYIM, VietnameseIM, PressAndHold, TrackpadIM, TransliterationIM, EmojiFunctionRowIM.  On the Mac each is an empty 480 x 392 window titled with the container name (KIM_Container, SCIM_Container, TCIM_Container for both TCIM and TYIM, VIM_Container, PAH_Container, TrackpadIM_Container, HIM_Container, EmojiFunctionRowIM) with the menus Name, File, Edit, Format (not in ours), View, Window, Help.  Bundle ids, versions and help projects are in `containers.txt`.

    sh build.sh OUTDIR      # macOS, builds all nine

The input methods themselves (the extensions that convert keystrokes) are not here.  CI: `.github/workflows/inputmethods.yml` is build-only.
