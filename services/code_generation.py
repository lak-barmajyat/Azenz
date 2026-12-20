"""Stateless code formatting shared by documents, articles, families, etc.

The caller reads the latest saved code for its own series. A preview reserves
nothing; saving must re-read under the caller's transaction/locking policy.
"""

import re
from collections.abc import Iterable


def next_code(last_code: str | None, *, prefix: str, width: int = 3) -> str:
    """Increment the trailing number, preserving the existing prefix and padding."""
    if last_code is None:
        return f"{prefix}{1:0{width}d}"
    match = re.fullmatch(r"(.*?)([0-9]+)", last_code)
    if match is None:
        raise ValueError("The last saved code must end with a number")
    stem, number = match.groups()
    return f"{stem}{int(number) + 1:0{len(number)}d}"


def next_available_code(saved_codes: Iterable[str], *, prefix: str, width: int = 3) -> str:
    """Return the next unused code in *prefix*'s numeric series.

    Previewing remains stateless: callers pass persisted codes and must repeat
    the lookup while holding their normal save-time lock before inserting.
    """
    values = [str(code) for code in saved_codes if code is not None]
    used = set(values)
    pattern = re.compile(rf"({re.escape(prefix)}.*?)([0-9]+)")
    latest_match = next(
        (match for code in values if (match := pattern.fullmatch(code)) is not None),
        None,
    )
    if latest_match is not None:
        stem = latest_match.group(1)
        saved_number = latest_match.group(2)
        number = int(saved_number) + 1
        code_width = len(saved_number)
    else:
        number = 1
        stem = prefix
        code_width = width
    candidate = f"{stem}{number:0{code_width}d}"
    while candidate in used:
        number += 1
        candidate = f"{stem}{number:0{code_width}d}"
    return candidate
