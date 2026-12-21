# Sets the environment in which a build takes its JDK, Android SDK, Gradle distribution and dependencies from local/, and takes none of them from the machine's own JDK, ~/.gradle, ~/.android or ~/.m2. Each script sources this file from the repository's root. To use ./gradlew or adb directly, source the file by hand from the repository's root:
#
#   . scripts/env.sh
. ./scripts/pins.txt

JAVA_HOME=$PWD/local/toolchain/jdk-$JDK_VERSION
ANDROID_HOME=$PWD/local/toolchain/android-sdk
ANDROID_SDK_ROOT=$ANDROID_HOME
# local/android is used in place of ~/.android. It holds the files of the android program.
ANDROID_USER_HOME=$PWD/local/android
# local/gradle is used in place of ~/.gradle. It holds the Gradle distribution, the dependencies and the daemons' files.
GRADLE_USER_HOME=$PWD/local/gradle
# adb looks for its key in ANDROID_USER_HOME, which is local/android here. The key that a device has authorized is the machine's key in ~/.android, so ADB_VENDOR_KEYS gives adb that key too.
ADB_VENDOR_KEYS=${ADB_VENDOR_KEYS:-$HOME/.android}
export JAVA_HOME ANDROID_HOME ANDROID_SDK_ROOT ANDROID_USER_HOME GRADLE_USER_HOME ADB_VENDOR_KEYS

case ":$PATH:" in
  *":$JAVA_HOME/bin:"*) ;;
  *) PATH=$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$PATH ;;
esac
export PATH
