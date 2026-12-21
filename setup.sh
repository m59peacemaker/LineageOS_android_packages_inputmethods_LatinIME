#!/bin/sh
# Puts what a build uses into local/, each part at the version that scripts/pins.txt gives: the JDK; Android's command-line tools; the SDK's platform, build-tools, NDK and platform-tools, which the android program of the command-line tools installs; and a Gradle home whose settings keep Gradle's files inside local/. The script fetches only the parts that are not in local/. If the command-line tools or a package of the SDK is in local/ at a version other than the pinned version, the script stops. The script writes nothing outside local/, except one line for scripts/ and one for local/ in .git/info/exclude, which keep the two out of git status on every source branch. The script runs with a POSIX shell, git, curl, tar, unzip, sha256sum and sha1sum, and scripts/gradle runs the script before each task.
#
#   scripts/setup.sh [--accept-android-terms]
#
# Installing the SDK's packages accepts Android's terms, https://developer.android.com/studio/terms. If the terms were not accepted in this local/ before and --accept-android-terms is not given, the script reads y or N from its input before it installs the packages. If the answer is not y, the script stops.
set -eu
cd "$(dirname "$0")/.."

stop() {
  echo "setup: $*" >&2
  exit 1
}

[ -x ./gradlew ] || stop "scripts/ belongs in a checkout of LatinIME's source, beside its gradlew"
. ./scripts/env.sh

accept_terms=no
for argument; do
  case $argument in
    --accept-android-terms) accept_terms=yes ;;
    *) stop "scripts/setup.sh [--accept-android-terms]" ;;
  esac
done

exclude=$(git rev-parse --git-path info/exclude)
for pattern in /scripts/ /local/; do
  if ! grep -qxF "$pattern" "$exclude" 2> /dev/null; then
    mkdir -p "$(dirname "$exclude")"
    echo "$pattern" >> "$exclude"
  fi
done

mkdir -p local/downloads local/toolchain local/android local/m2 "$GRADLE_USER_HOME"

# fetch URL sha256|sha1 CHECKSUM NAME. If local/downloads has no file NAME, the function downloads URL to NAME.part, and renames NAME.part to NAME after the download is complete. In both cases the function then computes the file's checksum. If the checksum is not CHECKSUM, the function renames the file to NAME.rejected and stops the script, so the next run downloads the file again.
fetch() {
  file=local/downloads/$4
  if [ ! -f "$file" ]; then
    echo "fetching $1"
    curl -fL --retry 3 -sS -o "$file.part" "$1"
    mv "$file.part" "$file"
  fi

  if ! echo "$3  $file" | "$2sum" -c - > /dev/null 2>&1; then
    mv "$file" "$file.rejected"
    stop "$file does not have the checksum scripts/pins.txt gives, and is now $file.rejected"
  fi
}

# unpack ARCHIVE TOP DESTINATION: unpacks ARCHIVE, whose one top directory is named TOP, into a temporary directory, and moves TOP to DESTINATION after the unpacking is complete, so DESTINATION never holds a part of the archive.
unpack() {
  unpacked=$(mktemp -d local/downloads/unpacked.XXXXXX)
  case $1 in
    *.zip) unzip -q "$1" -d "$unpacked" ;;
    *) tar -C "$unpacked" -xf "$1" ;;
  esac
  mkdir -p "$(dirname "$3")"
  mv "$unpacked/$2" "$3"
  rmdir "$unpacked"
}

if [ ! -x "$JAVA_HOME/bin/java" ]; then
  major=${JDK_VERSION%%.*}
  archive=OpenJDK${major}U-jdk_x64_linux_hotspot_$(echo "$JDK_VERSION" | tr + _).tar.gz
  fetch "https://github.com/adoptium/temurin$major-binaries/releases/download/jdk-$(echo "$JDK_VERSION" | sed 's/+/%2B/')/$archive" sha256 "$JDK_SHA256" "$archive"
  unpack "local/downloads/$archive" "jdk-$JDK_VERSION" "$JAVA_HOME"
fi

# revision DIRECTORY: prints the revision that the SDK package in DIRECTORY records in its source.properties. If the package is not installed, the function prints nothing.
revision() {
  sed -n 's/^Pkg\.Revision *= *//p' "$ANDROID_HOME/$1/source.properties" 2> /dev/null || true
}

command_line_tools=$ANDROID_HOME/cmdline-tools/latest
if [ ! -x "$command_line_tools/bin/android" ]; then
  archive=commandlinetools-linux-${CMDLINE_TOOLS_BUILD}_latest.zip
  fetch "https://dl.google.com/android/repository/$archive" sha1 "$CMDLINE_TOOLS_SHA1" "$archive"
  unpack "local/downloads/$archive" cmdline-tools "$command_line_tools"
fi

found=$(revision cmdline-tools/latest)
[ "$found" = "$CMDLINE_TOOLS_VERSION" ] || stop "local/toolchain/android-sdk/cmdline-tools/latest is $found, not $CMDLINE_TOOLS_VERSION"

# package DIRECTORY NAME VERSION. If the SDK package in DIRECTORY is not installed, the function adds NAME@VERSION to the list of packages to install. If the package is installed at a version other than VERSION, the function stops the script.
missing=
package() {
  found=$(revision "$1")
  case $found in
    "$3") ;;
    '') missing="$missing $2@$3" ;;
    *) stop "local/toolchain/android-sdk/$1 is $found, not $3" ;;
  esac
}

package platform-tools platform-tools "$ANDROID_PLATFORM_TOOLS"
package "platforms/android-$ANDROID_PLATFORM" "platforms/android-$ANDROID_PLATFORM" "$ANDROID_PLATFORM_REVISION"
package "build-tools/$ANDROID_BUILD_TOOLS" "build-tools/$ANDROID_BUILD_TOOLS" "$ANDROID_BUILD_TOOLS"
package "ndk/$ANDROID_NDK" "ndk/$ANDROID_NDK" "$ANDROID_NDK"

if [ -n "$missing" ]; then
  if [ "$accept_terms" = no ] && [ ! -f "$ANDROID_HOME/licenses/android-sdk-license" ]; then
    echo "Installing the Android SDK's packages accepts Android's terms:"
    echo "  https://developer.android.com/studio/terms"
    printf 'Accept them? [y/N] '
    read -r answer
    case $answer in
      [yY]*) ;;
      *) stop "Android's terms were not accepted" ;;
    esac
  fi

  echo "installing$missing"
  # Without --no-metrics, the android program sends data about its use to Google. The android program records the acceptance of the terms in the SDK's licenses directory, and with that record the Android Gradle plugin can fetch the SDK packages that a source branch uses beyond the pinned packages.
  # shellcheck disable=SC2086  # $missing is a list of packages
  "$command_line_tools/bin/android" --no-metrics sdk install $missing
fi

# Maven's local repository is ~/.m2 if no other directory is given to Gradle.
echo "systemProp.maven.repo.local=$PWD/local/m2" > "$GRADLE_USER_HOME/gradle.properties"
