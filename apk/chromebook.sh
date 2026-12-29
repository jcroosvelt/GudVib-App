#!/usr/bin/env bash
# Installe GudVib sur un Chromebook depuis le Terminal Linux, débogage ADB activé.
# wget -qO- https://github.com/jcroosvelt/GudVib-App/raw/main/apk/chromebook.sh | bash
set -euo pipefail

main() {
  local base=https://github.com/jcroosvelt/GudVib-App/raw/main/apk/beta
  local device=arc:5555 apk=GudVib.apk file abi tries=0

  if ! command -v adb >/dev/null; then
    echo "Préparation…"
    sudo apt-get update -qq </dev/null
    sudo apt-get install -y -qq adb </dev/null >/dev/null
  fi

  adb connect arc </dev/null >/dev/null
  echo "Acceptez la demande d'autorisation si elle s'affiche."
  until [ "$(adb -s $device get-state </dev/null 2>/dev/null)" = device ]; do
    tries=$((tries + 1))
    if [ "$tries" -gt 60 ]; then
      echo "Android ne répond pas. Vérifiez que le débogage ADB est activé, puis relancez."
      return 1
    fi
    sleep 2
  done

  abi=$(adb -s $device shell getprop ro.product.cpu.abi </dev/null | tr -d '\r')
  case $abi in x86*) apk=GudVib-intel.apk ;; esac

  echo "Téléchargement de GudVib…"
  file=$(mktemp --suffix=.apk)
  wget -qO "$file" "$base/$apk"

  echo "Installation…"
  adb -s $device install -r "$file" </dev/null
  rm -f "$file"
  echo "GudVib est installé."
}

main
