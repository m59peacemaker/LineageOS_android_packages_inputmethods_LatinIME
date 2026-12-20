# The environment in which a build takes its JDK, Android SDK, Gradle distribution and dependencies from local/, and none from the machine: the system's JDK, ~/.gradle, ~/.android and ~/.m2 are not used. Sourced from the repository's root, by each script here once it has gone there, or by hand to use ./gradlew or adb directly:
#
#   . scripts/env.sh
. ./scripts/pins.txt

JAVA_HOME=$PWD/local/toolchain/jdk-$JDK_VERSION
ANDROID_HOME=$PWD/local/toolchain/android-sdk
ANDROID_SDK_ROOT=$ANDROID_HOME
# In place of ~/.android: the key debug builds are signed with, and what the android program keeps.
ANDROID_USER_HOME=$PWD/local/android
# In place of ~/.gradle: the Gradle distribution, the dependencies, the daemons.
GRADLE_USER_HOME=$PWD/local/gradle
# The key a device trusts adb by is the machine's, not a part of the build, so adb keeps using it.
ADB_VENDOR_KEYS=${ADB_VENDOR_KEYS:-$HOME/.android}
export JAVA_HOME ANDROID_HOME ANDROID_SDK_ROOT ANDROID_USER_HOME GRADLE_USER_HOME ADB_VENDOR_KEYS

case ":$PATH:" in
  *":$JAVA_HOME/bin:"*) ;;
  *) PATH=$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$PATH ;;
esac
export PATH
