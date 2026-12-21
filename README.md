# Building LatinIME from this fork

The `devops` branch holds the scripts that build any source branch of the fork outside an Android tree, with the Gradle build that the source carries and a pinned toolchain. The branch has no history in common with the source. A git worktree checks the branch out as `scripts/` inside the source checkout, so the scripts stay in place whichever source branch is checked out, and no source branch contains the scripts.

```sh
git clone <the fork> LatinIME && cd LatinIME
git worktree add scripts devops # these scripts, beside the source
git switch feature/gamepad-support # or any branch to build
scripts/build-debug # local/build/LatinIME-debug.apk
```

The scripts run on x86-64 Linux with a POSIX shell, git, curl, tar, unzip, sha256sum and sha1sum. The first build fetches the toolchain, which is about 4 GB with the NDK and Gradle's dependencies. Installing the SDK's packages accepts Android's terms for the SDK, so before the first build installs them, `setup.sh` reads y or N from its input.

## Installing what the scripts build

`scripts/build-debug` builds the package `com.android.inputmethod.latin`, which a LineageOS device already has as a system app. The APK is signed with `java/shared.keystore`, the key that the source gives debug builds, which is AOSP's test key for the shared certificate. `adb install -r local/build/LatinIME-debug.apk` replaces the system keyboard only on a device whose system was signed with that test key. On any other device the install fails, because the two signatures differ.

`scripts/build-sideload` builds the same code as the package `com.android.inputmethod.latin.sideload`, which a device installs beside its system keyboard. `scripts/test` runs named test classes of the source on a device, against the sideload build.

## What is where

- `scripts/` is tracked on `devops`. `build-debug` and `build-sideload` build the two APKs. `test` runs test classes on a device. `gradle` runs any Gradle task, and the three other scripts run their tasks with `gradle`. `setup.sh` fetches the parts of the toolchain that are missing, and `gradle` runs `setup.sh` before each task. `pins.txt` holds the versions, and `env.sh` sets the environment. `sideload/` holds what the sideload build changes.
- `local/` is untracked. `local/` can be deleted at any time, because `setup.sh` and a build make it again. `local/toolchain` holds the JDK and the Android SDK with its NDK, `local/downloads` holds the downloaded archives, `local/gradle` and `local/m2` hold Gradle's distribution and dependencies, `local/android` is used in place of `~/.android`, and `local/build` holds the APKs.

A build uses nothing from the machine's own JDK, `~/.gradle`, `~/.android` or `~/.m2`. A build writes nothing outside `local/`, with two exceptions. Gradle writes its own output to `build` and `.gradle` in the source checkout, which upstream's `.gitignore` lists. `setup.sh` adds one line for `scripts/` and one for `local/` to `.git/info/exclude`, which keeps the two out of `git status` on every source branch.

## What is pinned

`pins.txt` pins the JDK, Android's command-line tools, and the SDK's platform, build-tools, NDK and platform-tools. The source pins Gradle in `gradle/wrapper` and the dependencies in `build.gradle`.

Two things are not pinned. The first is Google's `android` program, which installs the SDK's packages. The launcher in the command-line tools fetches the `android` program into `local/android` at the version that is current on the day of the fetch. `setup.sh` runs the program with `--no-metrics`, because without that option the program sends data about its use to Google. The second is any part of the SDK that a source branch uses beyond the pinned packages, which the Android Gradle plugin fetches itself.

## Branches

- Each `lineage-*` branch mirrors the branch of the same name of `upstream`, which is LineageOS/android_packages_inputmethods_LatinIME, and has no commits of the fork.
- Each `feature/*` branch starts from the `lineage-*` branch that the feature is for and holds changes to the source only, so the branch can be offered upstream without changes.
- `devops` is never merged into another branch.
