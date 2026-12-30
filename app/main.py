import csv
import json
import logging
import os
import urllib.request
from collections import defaultdict
from datetime import datetime, timezone, timedelta
from pathlib import Path

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
)
logger = logging.getLogger(__name__)

JST = timezone(timedelta(hours=9))


def load_sales_data(csv_path: str) -> list[dict]:
    """CSVファイルから売上レコードを読み込む"""
    path = Path(csv_path)
    if not path.exists():
        raise FileNotFoundError(f"入力ファイルが見つかりません: {csv_path}")

    with path.open(mode="r", encoding="utf-8", newline="") as f:
        reader = csv.DictReader(f)
        return list(reader)


def aggregate_sales(records: list[dict]) -> dict:
    """有効な売上（status == completed）を集計する"""
    total_amount = 0
    completed_count = 0
    cancelled_count = 0
    store_totals: dict[str, int] = defaultdict(int)

    for row in records:
        status = row.get("status", "").strip().lower()
        if status != "completed":
            cancelled_count += 1
            continue

        amount = int(row["amount"])
        store = row["store_name"].strip()

        total_amount += amount
        completed_count += 1
        store_totals[store] += amount

    # 店舗別売上を金額の降順にソート
    sorted_stores = dict(
        sorted(store_totals.items(), key=lambda item: item[1], reverse=True)
    )

    return {
        "total_amount": total_amount,
        "completed_count": completed_count,
        "cancelled_count": cancelled_count,
        "store_totals": sorted_stores,
    }


def format_notification_message(summary: dict, target_date: str) -> str:
    """チャット通知用のサマリーメッセージを整形する"""
    lines = [
        f"📊 **日次売上集計レポート（{target_date}）**",
        f"- **総売上金額**: ¥{summary['total_amount']:,}",
        f"- **有効注文件数**: {summary['completed_count']} 件（除外/キャンセル: {summary['cancelled_count']} 件）",
        "",
        "🏪 **店舗別売上内訳**",
    ]

    if not summary["store_totals"]:
        lines.append("- 売上データなし")
    else:
        for store, amount in summary["store_totals"].items():
            lines.append(f"- {store}: ¥{amount:,}")

    return "\n".join(lines)


def send_webhook(webhook_url: str, message: str) -> None:
    """Webhook URLへメッセージをPOST送信する（未設定時はDry-run）"""
    payload = json.dumps({"text": message, "content": message}).encode("utf-8")

    if not webhook_url or webhook_url == "DRY_RUN_PLACEHOLDER":
        logger.info("WEBHOOK_URL が未設定のため Dry-run モードで出力します。")
        print("\n--- [DRY-RUN 通知プレビュー] ---")
        print(message)
        print("---------------------------------\n")
        return

    req = urllib.request.Request(
        webhook_url,
        data=payload,
        headers={"Content-Type": "application/json", "User-Agent": "DailySalesBatch/1.0"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=10) as res:
        logger.info("Webhook 通知送信完了 (HTTP %s)", res.status)


def main() -> None:
    csv_path = os.getenv("CSV_PATH", "data/sample_sales.csv")
    webhook_url = os.getenv("WEBHOOK_URL", "").strip()
    target_date = os.getenv(
        "TARGET_DATE", datetime.now(JST).strftime("%Y-%m-%d")
    )

    logger.info("日次売上集計バッチを開始します (対象ファイル: %s)", csv_path)
    records = load_sales_data(csv_path)
    summary = aggregate_sales(records)
    message = format_notification_message(summary, target_date)
    send_webhook(webhook_url, message)
    logger.info("日次売上集計バッチが正常終了しました。")


if __name__ == "__main__":
    main()
