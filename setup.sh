#!/bin/sh
# What a build needs, made ready in local/: what is not there yet fetched, each at the version scripts/pins.txt gives: the JDK; Android's command-line tools, and by their android program the SDK's platform, build-tools, NDK and platform-tools; then a Gradle home whose settings keep Gradle inside local/ too. What is already there at its pinned version is kept, and a different version stops the script. Nothing is written outside local/, but for one line in .git/info/exclude, which keeps scripts/ and local/ out of git status on every source branch. It needs a POSIX shell, git, curl, tar, unzip, sha256sum and sha1sum; scripts/gradle runs it before each task.
#
#   scripts/setup.sh [--accept-android-terms]
#
# Installing the SDK's packages accepts Android's terms, https://developer.android.com/studio/terms: the script asks first, unless they were accepted in this local/ before or --accept-android-terms is given.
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

# Fetches a URL into local/downloads under a name, unless a file of that name is there, and checks the file against its checksum either way: fetch URL sha256|sha1 CHECKSUM NAME. A download takes its name only once it is whole, and a file with the wrong checksum is set aside, so that the next run fetches it again.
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

# Unpacks an archive whose one top directory is named $2 to $3, which takes its name only once it is whole.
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

# A part of the SDK's revision, as the package itself records it, or nothing if it is not there.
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

# Notes a package of the SDK to install if it is not there: package DIRECTORY NAME VERSION.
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
  # The android program reports how it is used to Google unless told not to. It records the acceptance in the SDK's licenses, which also lets the Android Gradle plugin fetch what a source branch needs beyond the pins.
  # shellcheck disable=SC2086  # $missing is a list of packages
  "$command_line_tools/bin/android" --no-metrics sdk install $missing
fi

# Maven's local repository is ~/.m2 unless Gradle is told otherwise.
echo "systemProp.maven.repo.local=$PWD/local/m2" > "$GRADLE_USER_HOME/gradle.properties"
