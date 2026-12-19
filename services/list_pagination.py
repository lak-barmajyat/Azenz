from __future__ import annotations

from dataclasses import dataclass
from typing import Any

PAGE_SIZE = 50


@dataclass(frozen=True)
class PageResult:
    records: list[dict[str, Any]]
    total_count: int


class ListPagination:
    """Keep append-only page state for database-backed list screens."""

    def __init__(self, page_size: int = PAGE_SIZE) -> None:
        self.page_size = page_size
        self.records: list[dict[str, Any]] = []
        self.total_count = 0

    @property
    def offset(self) -> int:
        return len(self.records)

    @property
    def has_more(self) -> bool:
        return len(self.records) < self.total_count

    def reset(self) -> None:
        self.records = []
        self.total_count = 0

    def replace(self, page: PageResult) -> None:
        self.records = self._unique(page.records)
        self.total_count = max(page.total_count, len(self.records))

    def append(self, page: PageResult) -> None:
        known_ids = {record.get("id") for record in self.records}
        self.records = [
            *self.records,
            *(record for record in page.records if record.get("id") not in known_ids),
        ]
        self.total_count = max(page.total_count, len(self.records))

    @staticmethod
    def _unique(records: list[dict[str, Any]]) -> list[dict[str, Any]]:
        seen: set[Any] = set()
        unique: list[dict[str, Any]] = []
        for record in records:
            record_id = record.get("id")
            if record_id in seen:
                continue
            seen.add(record_id)
            unique.append(record)
        return unique
