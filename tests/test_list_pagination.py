import unittest

from services.list_pagination import ListPagination, PageResult


class ListPaginationTests(unittest.TestCase):
    def test_default_page_size_is_fifty(self) -> None:
        self.assertEqual(ListPagination().page_size, 50)

    def test_pages_append_without_duplicates(self) -> None:
        pagination = ListPagination(page_size=2)
        pagination.replace(PageResult([{"id": 1}, {"id": 2}], 3))
        pagination.append(PageResult([{"id": 2}, {"id": 3}], 3))

        self.assertEqual(pagination.records, [{"id": 1}, {"id": 2}, {"id": 3}])
        self.assertFalse(pagination.has_more)

    def test_reset_clears_page_state(self) -> None:
        pagination = ListPagination()
        pagination.replace(PageResult([{"id": 1}], 80))

        pagination.reset()

        self.assertEqual(pagination.records, [])
        self.assertEqual(pagination.total_count, 0)
        self.assertEqual(pagination.offset, 0)
