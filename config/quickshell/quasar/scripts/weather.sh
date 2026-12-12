#!/bin/bash
# Погода одной строкой JSON. Ничего не печатает в поток ошибок: оболочка
# читает только stdout, а сломанный запрос должен выглядеть как пустой ответ,
# а не как мусор в разборе.
#
# Место берётся в таком порядке:
#   1. довод командной строки — город, заданный человеком в настройках;
#   2. часовой пояс системы: Asia/Yerevan -> Yerevan.
#
# По IP не определяем нарочно: с включённым VPN это покажет точку выхода, то
# есть погоду в чужой стране. Часовой пояс человек ставит сам и не забывает.
#
# Координаты кэшируются: геокодер дёргать на каждое обновление незачем, город
# меняется реже, чем погода.
set -u

CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/quasar"
CACHE="$CACHE_DIR/weather-place.json"
CITY="${1:-}"

if [ -z "$CITY" ]; then
    CITY="$(timedatectl show -p Timezone --value 2>/dev/null | cut -d/ -f2 | tr '_' ' ')"
fi
[ -n "$CITY" ] || exit 0

mkdir -p "$CACHE_DIR" 2>/dev/null || true

place=""
if [ -s "$CACHE" ] && [ "$(jq -r '.asked // ""' "$CACHE" 2>/dev/null)" = "$CITY" ]; then
    place="$(cat "$CACHE")"
fi

if [ -z "$place" ]; then
    encoded="$(printf '%s' "$CITY" | jq -sRr @uri)"
    found="$(curl -s --max-time 8 \
        "https://geocoding-api.open-meteo.com/v1/search?name=$encoded&count=1&language=en&format=json" \
        2>/dev/null | jq -c --arg asked "$CITY" \
        '.results[0] | select(. != null) | {asked: $asked, name, country, lat: .latitude, lon: .longitude}' 2>/dev/null)"
    [ -n "$found" ] || exit 0
    printf '%s' "$found" > "$CACHE"
    place="$found"
fi

lat="$(printf '%s' "$place" | jq -r '.lat')"
lon="$(printf '%s' "$place" | jq -r '.lon')"
[ -n "$lat" ] && [ "$lat" != "null" ] || exit 0

curl -s --max-time 10 \
    "https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m&hourly=temperature_2m,weather_code,is_day&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset&timezone=auto&forecast_days=7" \
    2>/dev/null | jq -c --argjson place "$place" '
    ( .current.time as $cur |
      ((.hourly.time // []) | bsearch($cur) // 0) as $idx |
      (if $idx < 0 then (- $idx - 1) else $idx end) as $start |
      {
        place: ($place.name + ", " + $place.country),
        temp: .current.temperature_2m,
        feels: .current.apparent_temperature,
        humidity: .current.relative_humidity_2m,
        wind: .current.wind_speed_10m,
        code: .current.weather_code,
        sunrise: ((.daily.sunrise[0] // "") | split("T")[1] // "06:00"),
        sunset: ((.daily.sunset[0] // "") | split("T")[1] // "19:00"),
        hourly: [range($start; $start + 6) as $i | {
            time: ((.hourly.time[$i] // "") | split("T")[1] // "--:--"),
            temp: (.hourly.temperature_2m[$i] | round),
            code: (.hourly.weather_code[$i] // 0),
            is_day: (.hourly.is_day[$i] // 1)
        }],
        days: [range(0; (.daily.time | length)) as $i | {
            date: .daily.time[$i],
            code: .daily.weather_code[$i],
            max: .daily.temperature_2m_max[$i],
            min: .daily.temperature_2m_min[$i]
        }]
      }
    )' 2>/dev/null

