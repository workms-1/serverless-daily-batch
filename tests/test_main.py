import unittest
from app.main import aggregate_sales, format_notification_message, load_sales_data


class TestDailySalesBatch(unittest.TestCase):
    def test_load_and_aggregate_sample_csv(self):
        records = load_sales_data("data/sample_sales.csv")
        summary = aggregate_sales(records)

        # completed のみ集計されること（3200 + 1800 + 950 + 2700 + 5400 = 14050）
        self.assertEqual(summary["total_amount"], 14050)
        self.assertEqual(summary["completed_count"], 5)
        self.assertEqual(summary["cancelled_count"], 1)

        # 店舗別金額（新宿店: 9550, 渋谷店: 4500）
        self.assertEqual(summary["store_totals"]["新宿店"], 9550)
        self.assertEqual(summary["store_totals"]["渋谷店"], 4500)
        self.assertNotIn("池袋店", summary["store_totals"])

    def test_format_notification_message(self):
        summary = {
            "total_amount": 14050,
            "completed_count": 5,
            "cancelled_count": 1,
            "store_totals": {"新宿店": 9550, "渋谷店": 4500},
        }
        msg = format_notification_message(summary, "2026-12-30")
        self.assertIn("2026-12-30", msg)
        self.assertIn("¥14,050", msg)
        self.assertIn("新宿店: ¥9,550", msg)


if __name__ == "__main__":
    unittest.main()
