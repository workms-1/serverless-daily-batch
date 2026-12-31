# 毎日の業務データ自動集計＆チャット通知基盤（Serverless Daily Batch）

Google Cloud のマネージドサービス（**Cloud Scheduler / Cloud Run Jobs / Secret Manager / Artifact Registry**）を組み合わせ、日次業務データ（売上 CSV）の自動集計とチャット（Slack / Discord）へのレポート通知を完全自動化するサーバーレスバッチ基盤です。

インフラ構築は **Terraform** で完全にコード化（IaC）し、アプリケーションのテストからコンテナビルド・デプロイまでは **GitHub Actions + Workload Identity Federation（WIF）** によるキーレス CI/CD パイプラインで自動化しています。

---

## システム構成図（Architecture）

```mermaid
flowchart LR
    subgraph Schedule["1. 日次定時実行フロー（毎日 08:30 JST）"]
        CS["Cloud Scheduler<br/>(sa-scheduler-invoker)"] -->|OAuth2 POST| CRJ["Cloud Run Jobs<br/>(Python 3.12 Batch)"]
        SM["Secret Manager<br/>(Webhook URL)"] -.->|実行時注入| CRJ
        CRJ -->|HTTPS POST| CHAT["Slack / Discord<br/>(通知チャンネル)"]
    end

    subgraph CICD["2. CI/CD 自動デプロイフロー（main マージ時）"]
        GHA["GitHub Actions<br/>(Test & Build)"] -->|OIDC トークン| WIF["Workload Identity<br/>Federation"]
        WIF -->|権限借用| SA_DEP["sa-github-deployer"]
        GHA -->|Docker Push| GAR["Artifact Registry"]
        SA_DEP -->|Job Image 更新| CRJ
    end
```

---

## 技術選定と設計のポイント

| 領域 | 採用技術 | 選定理由・設計意図 |
| :--- | :--- | :--- |
| **実行基盤** | **Cloud Run Jobs** | 実行時間のみ課金されるサーバーレス実行環境。常時起動サーバー（Compute Engine 等）が不要で、日次バッチに最適。 |
| **定時起動** | **Cloud Scheduler** | マネージドな cron スケジューラ。OAuth2 トークン認証により、認証済みサービスアカウントからのみジョブ起動を許可。 |
| **秘匿情報管理** | **Secret Manager** | Webhook URL をコードや環境変数に平文保存せず、実行時にコンテナ環境変数へ安全に注入。未設定時は Dry-run モードで動作。 |
| **IaC** | **Terraform** | API 有効化・IAM・Secret・Artifact Registry・Cloud Run Jobs・Scheduler・WIF まで全リソースをコード管理し、再現性と環境破棄を容易化。 |
| **CI/CD** | **GitHub Actions + WIF** | 長期有効なサービスアカウントキー（JSON）を一切発行・保管せず、OIDC 連携による一時認証で安全に自動テスト・デプロイを実行。 |

---

## セキュリティ設計（最小権限の原則）

役割ごとに専用のサービスアカウント（SA）を 3 つに分離し、それぞれに必要最小限の IAM ロールのみを付与しています。

1. **`sa-batch-runner`（バッチ実行用）**
   * `roles/secretmanager.secretAccessor`（対象シークレット単位で付与）
   * `roles/storage.objectViewer`（対象バケット単位で付与）
2. **`sa-scheduler-invoker`（定時起動用）**
   * `roles/run.invoker`（対象 Cloud Run Job 単位で付与）
3. **`sa-github-deployer`（CI/CD デプロイ用）**
   * `roles/artifactregistry.writer`（対象リポジトリ単位で付与）
   * `roles/run.developer`（Cloud Run Jobs のイメージ更新用）
   * `roles/iam.serviceAccountUser`（`sa-batch-runner` に対する借用権限のみ）
   * `roles/iam.workloadIdentityUser`（対象 GitHub リポジトリからの OIDC 認証のみ許可）

---

## コスト設計（月額ほぼ 0 円のサーバーレス運用）

* **Cloud Run Jobs**: 1 日 1 回（数秒〜十数秒）の起動のみのため、Google Cloud 無料枠内に収まり実質 **0 円**。
* **Cloud Scheduler**: 3 ジョブまで無料枠対象（本構成は 1 ジョブ）のため **0 円**。
* **Secret Manager**: アクティブシークレットバージョン 6 件まで・月 10,000 アクセスまで無料枠対象のため **0 円**。
* **Artifact Registry**: 0.5 GB まで無料枠対象（軽量な `python:3.12-slim` ベースイメージを使用）。

---

## ディレクトリ構成

```text
.
├── .github/
│   └── workflows/
│       └── deploy.yml          # CI/CD ワークフロー（ユニットテスト・Docker Build/Push・Cloud Run Jobs 更新）
├── app/
│   ├── Dockerfile              # 非 root ユーザー実行対応の本番用コンテナ定義
│   ├── __init__.py
│   └── main.py                 # 売上 CSV 集計・レポート整形・Webhook 送信処理
├── data/
│   └── sample_sales.csv        # サンプル売上データ
├── docs/
│   └── operations.md           # 環境構築・運用・障害対応・リソース削除手順書
├── terraform/
│   ├── apis.tf                 # 必要な Google Cloud API の有効化
│   ├── artifact.tf             # Artifact Registry リポジトリ定義
│   ├── batch.tf                # Secret Manager / Cloud Run Jobs / Cloud Scheduler 定義
│   ├── iam.tf                  # 専用サービスアカウントと最小権限 IAM 定義
│   ├── outputs.tf              # デプロイ後出力値（WIF Provider / SA Email 等）
│   ├── storage.tf              # 入力データ格納用 GCS バケット定義
│   ├── terraform.tfvars.example
│   ├── variables.tf
│   ├── versions.tf
│   └── wif.tf                  # GitHub Actions 連携用 Workload Identity Federation 定義
└── tests/
    ├── __init__.py
    └── test_main.py            # 集計ロジック・レポート整形・Dry-run のユニットテスト
```

---

## ローカル実行・テスト方法

外部ライブラリに依存しない Python 標準ライブラリのみで動作するため、すぐにテスト・動作確認が可能です。

```bash
# ユニットテストの実行
python3 -m unittest discover -s tests -v

# Dry-run モードでのローカル動作確認（WEBHOOK_URL 未設定時は標準出力にプレビュー表示）
python3 app/main.py
```

詳細なインフラ構築・デプロイ・運用およびリソース削除手順は [docs/operations.md](docs/operations.md) を参照してください。
