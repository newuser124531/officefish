"""Summarise the fictional Tideglass bookings."""

import json
from pathlib import Path


def available_places(session: dict) -> int:
    """Return the number of unbooked places in a session."""
    capacity = session["capacity"]
    booked = session["booked"]
    if not 0 <= booked <= capacity:
        raise ValueError(f"Invalid booking count for {session['site']}")
    return capacity - booked


def main() -> None:
    data_path = Path(__file__).with_name("tideglass-sessions.json")
    data = json.loads(data_path.read_text(encoding="utf-8"))
    sessions = data["sessions"]

    print(data["event"])
    for session in sessions:
        places = available_places(session)
        print(f"{session['activity']:<18} {places:>2} available")

    total = sum(available_places(session) for session in sessions)
    print(f"\n{total} places available across all sessions")


if __name__ == "__main__":
    main()
