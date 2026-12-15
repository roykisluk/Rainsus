#!/usr/bin/env bash
# Records public weather data for the app's package and tests. Run from anywhere.
#   tools/record.sh places            writes the 175 IMS forecast points (Hebrew and English names) to the package's places.json
#   tools/record.sh <folder> <id>     writes <folder>/open-meteo.json and <folder>/ims.json for place <id>, as received
# The Open-Meteo address is the one load() in public/index.html builds plus the app's own cloud_cover, relative_humidity_2m and uv_index.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
places=$root/app/RainsusCore/Sources/RainsusCore/Data/places.json
if [ "${1:-}" = places ]; then
  mkdir -p "$(dirname "$places")"
  en=$(mktemp); curl -fsS https://ims.gov.il/en/locations_info | jq '[.data[] | {key: .lid, value: .name}] | from_entries' > "$en"
  curl -fsS https://ims.gov.il/he/locations_info \
    | jq --slurpfile en "$en" '[.data[] | {id: .lid, name, en: $en[0][.lid], lat: (.lat|tonumber), lon: (.lon|tonumber)}] | sort_by(.id|tonumber)' > "$places.new"
  mv "$places.new" "$places"; rm -f "$en"
  echo "$(jq length "$places") places in $places"
  exit 0
fi
[ $# -eq 2 ] || { echo "usage: tools/record.sh places | tools/record.sh <folder> <id>" >&2; exit 2; }
dir=$1 id=$2
read -r lat lon < <(jq -r --arg id "$id" '.[] | select(.id == $id) | "\(.lat) \(.lon)"' "$places") || true
[ -n "${lat:-}" ] || { echo "record.sh: no place $id in $places" >&2; exit 1; }
models=ecmwf_ifs,ecmwf_ifs025,ecmwf_aifs025_single,icon_global,icon_eu,gfs_global,ncep_aigfs025,meteofrance_arpege_world,meteofrance_arpege_europe,ukmo_global_deterministic_10km,gem_global,jma_gsm,cma_grapes_global
mkdir -p "$dir"
curl -fsS -o "$dir/open-meteo.json" "https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&hourly=temperature_2m,precipitation,wind_speed_10m,wind_gusts_10m,cloud_cover,relative_humidity_2m,uv_index&models=$models&forecast_hours=169&timeformat=unixtime"
curl -fsS -o "$dir/ims.json" "https://ims.gov.il/he/forecast_data/$id"
echo "recorded place $id into $dir"
