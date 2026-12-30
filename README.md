# 毎日の業務データ自動集計＆チャット通知基盤

## 概要
Google Cloud（Cloud Scheduler / Cloud Run Jobs / Secret Manager）を用い、日次業務データの自動集計とチャット通知を行うサーバーレスバッチ基盤です。
インフラは Terraform でコード化し、GitHub Actions（Workload Identity Federation）による自動デプロイに対応しています。

## ディレクトリ構成
- `app/`: バッチ処理アプリケーション（Python）
- `terraform/`: Google Cloud リソース定義（IaC）
- `docs/`: アーキテクチャ設計・運用手順書
- `.github/workflows/`: CI/CD ワークフロー定義
