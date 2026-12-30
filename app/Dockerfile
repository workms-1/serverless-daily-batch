FROM python:3.12-slim

# Python の出力をバッファリングせず即座にログ出力する（Cloud Run 推奨設定）
ENV PYTHONUNBUFFERED=1

WORKDIR /app

# セキュリティ向上のため非 root ユーザーを作成・使用
RUN useradd --create-home appuser
USER appuser

# アプリ本体とサンプルデータをコピー
COPY --chown=appuser:appuser app/ /app/app/
COPY --chown=appuser:appuser data/ /app/data/

ENTRYPOINT ["python", "app/main.py"]
