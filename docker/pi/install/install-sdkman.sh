#!/bin/bash
set -e

export SDKMAN_DIR="${SDKMAN_DIR:-/sdkman}"
export SDKMAN_NON_INTERACTIVE=true

for cmd in curl zip unzip; do
	if ! command -v "$cmd" >/dev/null 2>&1; then
		echo "Missing required command: $cmd" >&2
		exit 1
	fi
done

if [ ! -s "$SDKMAN_DIR/bin/sdkman-init.sh" ]; then
	curl -s "https://get.sdkman.io?ci=true" | bash
fi

# shellcheck disable=SC1091
source "$SDKMAN_DIR/bin/sdkman-init.sh"

if [ -f "$SDKMAN_DIR/etc/config" ]; then
	sed -i 's/^sdkman_auto_answer=.*/sdkman_auto_answer=true/' "$SDKMAN_DIR/etc/config"
fi

OLD_JAVA_VERSION="21.0.12-amzn"
JAVA_VERSION="25.0.4-amzn"
GRADLE_VERSION="9.7.0"

echo "Installing Java $JAVA_VERSION"
sdk install java "$OLD_JAVA_VERSION"
sdk install java "$JAVA_VERSION"
sdk default java "$JAVA_VERSION"
sdk use java "$JAVA_VERSION"

echo "Installing Gradle $GRADLE_VERSION"
sdk install gradle "$GRADLE_VERSION"
sdk default gradle "$GRADLE_VERSION"
sdk use gradle "$GRADLE_VERSION"

java -version
gradle --version
