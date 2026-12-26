# Build

Xcode 27 with the command line tools is needed.

```sh
scripts/audiocpp.sh            # once: downloads the speech library
scripts/run.sh Titron          # builds and starts the app
scripts/dmg.sh                 # builds the DMG
cd Packages/Titron && xcrun swift test
```

GitHub Actions runs the tests and builds a DMG for every change to `main`. How a release is made: [PROGRESS.md](PROGRESS.md#release).

To check a downloaded DMG, compare the output of `shasum -a 256 Titron-*.dmg` with the number in the notes of the release.

The licences of the libraries inside the app are in [ThirdPartyLicenses.txt](../Packages/Titron/Resources/ThirdPartyLicenses.txt), those of the models in [MODELS.md](MODELS.md).
