#!/usr/bin/env bash
#
# Idempotent setup for the ART (Amartus Reporting Tool) Spring MVC WAR app.
#
# The app targets Java 8 and uses the javax.servlet API, so it is built with a
# JDK 8 toolchain and served by Tomcat 9 (Tomcat 10+ switched to jakarta.* and
# is incompatible). Everything is installed under /opt so it survives into a
# prebuilt environment snapshot, and each step is safe to re-run.
set -euo pipefail

JDK8_HOME=/opt/jdk8
TOMCAT_HOME=/opt/tomcat9
TOMCAT_VERSION=9.0.107
JDK8_URL="https://api.adoptium.net/v3/binary/latest/8/ga/linux/x64/jdk/hotspot/normal/eclipse"
TOMCAT_URL="https://archive.apache.org/dist/tomcat/tomcat-9/v${TOMCAT_VERSION}/bin/apache-tomcat-${TOMCAT_VERSION}.tar.gz"

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "==> Ensuring Maven is installed"
if ! command -v mvn >/dev/null 2>&1; then
  sudo apt-get update -qq
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq maven
fi

echo "==> Ensuring Temurin JDK 8 is installed at ${JDK8_HOME}"
if [ ! -x "${JDK8_HOME}/bin/javac" ]; then
  tmp="$(mktemp)"
  curl -fsSL -o "${tmp}" "${JDK8_URL}"
  sudo mkdir -p "${JDK8_HOME}"
  sudo tar -xzf "${tmp}" -C "${JDK8_HOME}" --strip-components=1
  rm -f "${tmp}"
fi

echo "==> Ensuring Tomcat 9 is installed at ${TOMCAT_HOME}"
if [ ! -x "${TOMCAT_HOME}/bin/catalina.sh" ]; then
  tmp="$(mktemp)"
  curl -fsSL -o "${tmp}" "${TOMCAT_URL}"
  sudo mkdir -p "${TOMCAT_HOME}"
  sudo tar -xzf "${tmp}" -C "${TOMCAT_HOME}" --strip-components=1
  rm -f "${tmp}"
fi
# Make Tomcat writable by the runtime user so it can deploy and expand webapps.
sudo chown -R "$(id -un):$(id -gn)" "${TOMCAT_HOME}"

echo "==> Building the WAR with JDK 8"
export JAVA_HOME="${JDK8_HOME}"
export PATH="${JAVA_HOME}/bin:${PATH}"
mvn -B -f "${REPO_DIR}/pom.xml" clean package

echo "==> Deploying WAR as Tomcat ROOT application"
rm -rf "${TOMCAT_HOME}/webapps/ROOT" "${TOMCAT_HOME}/webapps/ROOT.war"
cp "${REPO_DIR}/target/art.war" "${TOMCAT_HOME}/webapps/ROOT.war"

echo "==> Setup complete. Start the server with: JAVA_HOME=${JDK8_HOME} ${TOMCAT_HOME}/bin/catalina.sh run"
