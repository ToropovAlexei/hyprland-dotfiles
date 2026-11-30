#!/usr/bin/env python3

import json
import time
from datetime import datetime
from urllib.request import urlopen


CITY = "Нижний Новгород"
URL = (
    "https://api.open-meteo.com/v1/forecast?latitude=56.3269&longitude=44.0059"
    "&current=temperature_2m,apparent_temperature,weather_code,wind_speed_10m"
    "&timezone=Europe%2FMoscow&forecast_days=1"
)
CONDITIONS = (
    ((0,), "☀", "Ясно"),
    ((1, 2), "⛅", "Переменная облачность"),
    ((3,), "☁", "Пасмурно"),
    ((45, 48), "≋", "Туман"),
    ((51, 53, 55, 56, 57), "☂", "Морось"),
    ((61, 63, 65, 66, 67, 80, 81, 82), "☂", "Дождь"),
    ((71, 73, 75, 77, 85, 86), "❄", "Снег"),
    ((95, 96, 99), "ϟ", "Гроза"),
)


def temperature(value):
    return f"{round(value)}°".replace("-", "−")


def read_weather():
    with urlopen(URL, timeout=8) as response:
        current = json.load(response)["current"]

    code = current["weather_code"]
    icon, condition = next(
        ((symbol, label) for codes, symbol, label in CONDITIONS if code in codes),
        ("", "Погодное явление неизвестно"),
    )
    degrees = temperature(current["temperature_2m"])
    feels_like = temperature(current["apparent_temperature"])
    wind = round(current["wind_speed_10m"])
    observed = datetime.fromisoformat(current["time"]).strftime("%H:%M")
    return {
        "text": f"{icon} {degrees}".strip(),
        "alt": str(code),
        "tooltip": "\n".join((
            CITY,
            f"{condition}, {degrees}",
            f"Ощущается как {feels_like}",
            f"Ветер {wind} км/ч",
            f"Open-Meteo · {observed}",
        )),
    }


def main():
    last = {"text": "—°", "alt": "unavailable", "tooltip": CITY}
    while True:
        try:
            last = read_weather()
            display = last
            delay = 600
        except (OSError, ValueError, KeyError, TypeError, OverflowError):
            display = {**last, "tooltip": last["tooltip"] + "\nПогода временно не обновляется"}
            delay = 60

        print(json.dumps(display, ensure_ascii=False), flush=True)
        time.sleep(delay)


if __name__ == "__main__":
    main()
