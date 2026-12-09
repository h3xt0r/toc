#!/usr/bin/env bash
#
# Reducir los locales generados en Kubuntu 24.04 a solo:
#   en_US.UTF-8   (obligatorio / idioma activo)
#   es_MX.UTF-8   (español de México)
#   de_DE.UTF-8   (alemán de Alemania)
#
# Causa del problema: el paquete language-pack-en-base deja un archivo
# /var/lib/locales/supported.d/en con TODOS los locales ingleses.
# `locale-gen` compila todo lo que aparezca en supported.d/* + /etc/locale.gen,
# por eso se generaban en_AG, en_AU, en_GB, etc. aunque no los pidieras.
#
# Este script:
#   1) deja /etc/locale.gen con solo los 3 locales deseados
#   2) neutraliza supported.d/en mediante una diversión de dpkg, para que
#      NO vuelva a aparecer tras actualizar los paquetes
#   3) sincroniza la configuración de debconf
#   4) regenera el archivo compilado (locale-archive) solo con esos 3
#
# Uso:  sudo bash /home/kritt/reducir-locales.sh
#
#  Revertir:
# sudo dpkg-divert --local --rename --remove /var/lib/locales/supported.d/en
# sudo cp /etc/locale.gen.bak-<fecha> /etc/locale.gen
# sudo locale-gen
# (los respaldos quedan en /etc/locale.gen.bak-* y /var/backups/locales-supported-en.bak-*).
# - Alternativa más "limpia" pero invasiva: eliminar los 5 paquetes language-pack-*-en 
# (solo quita # # traducciones al inglés, que en su mayoría son no-ops). 

set -euo pipefail

SUPPORTED_DIR=/var/lib/locales/supported.d
SUPPORTED_EN="$SUPPORTED_DIR/en"
LOCALE_GEN=/etc/locale.gen
DIVERT_TO=/var/backups/locales-supported-en.distrib
STAMP="$(date +%Y%m%d-%H%M%S)"

if [ "$(id -u)" -ne 0 ]; then
  echo "ERROR: ejecútalo con sudo." >&2
  exit 1
fi

echo "== 1/5 Respaldos =="
cp -a "$LOCALE_GEN" "/etc/locale.gen.bak-$STAMP"
[ -f "$SUPPORTED_EN" ] && cp -a "$SUPPORTED_EN" "/var/backups/locales-supported-en.bak-$STAMP"
echo "  /etc/locale.gen.bak-$STAMP"

echo "== 2/5 Escribiendo $LOCALE_GEN =="
cat > "$LOCALE_GEN" <<'EOF'
en_US.UTF-8 UTF-8
es_MX.UTF-8 UTF-8
de_DE.UTF-8 UTF-8
EOF
cat "$LOCALE_GEN"

echo "== 3/5 Neutralizando $SUPPORTED_EN (a prueba de upgrades) =="
if ! dpkg-divert --list | grep -qF "diversion of $SUPPORTED_EN to"; then
  dpkg-divert --local --rename --divert "$DIVERT_TO" --add "$SUPPORTED_EN"
fi
# Dejamos solo en_US por si otra herramienta lee este archivo.
printf 'en_US.UTF-8 UTF-8\n' > "$SUPPORTED_EN"

echo "== 4/5 Sincronizando debconf =="
echo "locales locales/locales_to_be_generated multiselect en_US.UTF-8 UTF-8, es_MX.UTF-8 UTF-8, de_DE.UTF-8 UTF-8" | debconf-set-selections
echo "locales locales/default_environment_locale select en_US.UTF-8" | debconf-set-selections

echo "== 5/5 Regenerando locales (esto reconstruye el archive desde cero) =="
locale-gen

echo
echo "== Listo. Locales compilados ahora: =="
locale -a
