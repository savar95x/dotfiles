#!/usr/bin/env python3
"""The month in the clock panel.

month.py [YYYY-MM]        that month (or this one) as JSON, for eww
month.py show [YYYY-MM]   put it in the panel
"""
import calendar, datetime, json, subprocess, sys


def first_weekday():
    # the locale counts from Sunday = 1, Python from Monday = 0
    try:
        return (int(subprocess.check_output(["locale", "first_weekday"])) + 5) % 7
    except (OSError, ValueError, subprocess.CalledProcessError):
        return 0


def month(text=None):
    today = datetime.date.today()
    first = datetime.date.fromisoformat(text + "-01") if text else today.replace(day=1)
    start = first_weekday()
    day = first - datetime.timedelta(days=(first.weekday() - start) % 7)
    weeks = []
    for _ in range(6):  # always six, so the panel keeps its height
        week = []
        for _ in range(7):
            kind = "today" if day == today else "other" if day.month != first.month else ""
            week.append({"day": day.day, "kind": kind})
            day += datetime.timedelta(days=1)
        weeks.append(week)
    return {
        "month": first.strftime("%B %Y"),
        "prev": (first - datetime.timedelta(days=1)).strftime("%Y-%m"),
        "next": (first + datetime.timedelta(days=31)).strftime("%Y-%m"),
        "days": [calendar.day_abbr[(start + i) % 7][:2] for i in range(7)],
        "weeks": weeks,
    }


args = sys.argv[1:]
if args[:1] == ["show"]:
    subprocess.run(["eww", "update", "cal=" + json.dumps(month(*args[1:2]))])
else:
    print(json.dumps(month(*args[:1])))
