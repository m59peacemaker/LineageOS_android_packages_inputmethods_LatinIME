# Building LatinIME from this fork

This is the `devops` branch: the scripts that build any source branch of the fork outside an Android tree, by the Gradle build the source carries, with a pinned toolchain. It shares no history with the source, and is checked out beside it, as `scripts/`, by a git worktree, so that it stays in place whichever source branch is checked out, and no source branch contains it.

```sh
git clone <the fork> LatinIME && cd LatinIME
git worktree add scripts devops # these scripts, beside the source
git switch feature/gamepad-support # or any branch to build
scripts/build-debug # local/build/LatinIME-debug.apk
```

It builds on x86-64 Linux, with a POSIX shell, git, curl, tar, unzip, sha256sum and sha1sum. The first build fetches the toolchain, about 4 GB with the NDK and Gradle's dependencies, and asks before it accepts Android's terms for the SDK.

## Installing what it builds

The APK is the package `com.android.inputmethod.latin`, the one a LineageOS device already has as a system app, signed with the key the source gives debug builds, `java/shared.keystore`, which is AOSP's test key for the shared certificate. `adb install -r local/build/LatinIME-debug.apk` replaces the system's keyboard only on a device whose system was signed with that same test key; any other device refuses it, since the signatures differ.

## What is where

- `scripts/`, tracked on `devops`: `build-debug`; `build-sideload`, which builds the APK that installs beside a device's own keyboard; `test`, which runs named test classes of the source on a device, against that APK; `gradle`, which runs any Gradle task, and which `build-debug` goes through; `setup.sh`, which `gradle` runs first, and which fetches what is missing; `pins.txt`, the versions; `env.sh`, the environment.
- `local/`, untracked, and safe to delete at any time, since `setup.sh` and a build make it again: `local/toolchain`, the JDK and the Android SDK with its NDK; `local/downloads`, what was downloaded; `local/gradle` and `local/m2`, Gradle's distribution and dependencies; `local/android`, in place of `~/.android`; `local/build`, the APK.

Nothing is used from the machine's own JDK, `~/.gradle`, `~/.android` or `~/.m2`, and nothing is written outside `local/`, but for Gradle's own output in the source checkout, `build` and `.gradle`, which upstream ignores, and one line `setup.sh` adds to `.git/info/exclude`, which keeps `scripts/` and `local/` out of `git status` on every source branch.

## What is pinned

`pins.txt` pins the JDK, Android's command-line tools, and the SDK's platform, build-tools, NDK and platform-tools. The source pins Gradle (`gradle/wrapper`) and the dependencies (`build.gradle`).

Two things are not pinned. Google's `android` program, which installs the SDK's packages, is fetched by the launcher in the command-line tools at whatever version is current, into `local/android`; `setup.sh` runs it with `--no-metrics`, without which it reports how it is used to Google. And what a source branch needs of the SDK beyond the pins, the Android Gradle plugin fetches itself.

## Branches

- `lineage-*` branches mirror `upstream`, LineageOS/android_packages_inputmethods_LatinIME, and take no commits of the fork.
- `feature/*` branches start from the `lineage-*` branch they are for, and hold changes to the source only, so that each can be offered upstream as it is.
- `devops` is this branch. It is never merged into another.
