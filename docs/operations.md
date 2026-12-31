# 運用・構築・障害対応手順書

本ドキュメントでは、`serverless-daily-batch` の初回構築から日常運用、トラブルシューティング、環境破棄までの手順をまとめます。

---

## 1. 初回構築手順

### 1.1 Terraform によるインフラ構築
```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
# terraform.tfvars の project_id と github_repository を環境に合わせて編集

terraform init
terraform plan
terraform apply
```

### 1.2 GitHub Actions 変数（Repository Variables）の設定
`terraform output` で出力された値をもとに、GitHub リポジトリの **Settings > Secrets and variables > Actions > Variables** に以下を登録します。

| Variable Name | 設定値 |
| :--- | :--- |
| `GCP_PROJECT_ID` | Google Cloud プロジェクト ID |
| `GCP_REGION` | `asia-northeast1` |
| `WIF_PROVIDER` | `terraform output workload_identity_provider` の値 |
| `WIF_SERVICE_ACCOUNT` | `terraform output github_deployer_sa_email` の値 |
| `GAR_REPOSITORY` | `terraform output artifact_registry_repo` の値 |

### 1.3 チャット通知用 Webhook URL の登録
Slack または Discord で発行した Incoming Webhook URL を Secret Manager に登録します（シェル履歴に URL を残さないよう標準入力経由で登録）。

```bash
read -rsp "Webhook URL: " WEBHOOK_URL_INPUT && echo ""
printf '%s' "\$WEBHOOK_URL_INPUT" | gcloud secrets versions add serverless-daily-batch-webhook-url \
  --data-file=- \
  --project=<YOUR_PROJECT_ID>
unset WEBHOOK_URL_INPUT
```

---

## 2. 日常運用・動作確認コマンド

### 2.1 手動での定時実行テスト（Scheduler 経由）
```bash
gcloud scheduler jobs run serverless-daily-batch-trigger \
  --location=asia-northeast1 \
  --project=<YOUR_PROJECT_ID>
```

### 2.2 Cloud Run Jobs の直接実行
```bash
gcloud run jobs execute serverless-daily-batch \
  --region=asia-northeast1 \
  --project=<YOUR_PROJECT_ID> \
  --wait
```

### 2.3 実行履歴とアプリケーションログの確認
```bash
# 直近の実行ステータス一覧
gcloud run jobs executions list \
  --job=serverless-daily-batch \
  --region=asia-northeast1 \
  --project=<YOUR_PROJECT_ID> \
  --limit=5

# 実行ログの確認
gcloud logging read 'resource.type="cloud_run_job" AND resource.labels.job_name="serverless-daily-batch"' \
  --project=<YOUR_PROJECT_ID> \
  --limit=20 \
  --format="table(timestamp,severity,textPayload)"
```

---

## 3. 障害対応（トラブルシューティング）

| 症状 | 想定原因 | 確認・対処手順 |
| :--- | :--- | :--- |
| **定時時刻にジョブが起動しない** | Cloud Scheduler の認証エラーまたはエンドポイント誤り | `gcloud logging read 'resource.type="cloud_scheduler_job"'` で HTTP ステータスを確認（403 なら `sa-scheduler-invoker` の `roles/run.invoker` 権限、404 ならターゲット URI を確認）。 |
| **ジョブが起動直後に失敗する** | Secret Manager 参照権限不足、またはシークレットバージョン未登録 | `sa-batch-runner` に `roles/secretmanager.secretAccessor` が付与されているか、および `latest` バージョンが有効か確認。 |
| **ジョブは成功するがチャットに届かない** | Webhook URL の失効・誤り、または `DRY_RUN_PLACEHOLDER` のまま | Cloud Logging に `DRY-RUN 通知プレビュー` が出力されている場合は Secret Manager に有効な Webhook URL を追加。HTTP 4xx/5xx の場合はチャット側の Webhook 設定を再発行して更新。 |
| **GitHub Actions のデプロイが失敗する** | WIF 属性条件（リポジトリ名不一致）または IAM 権限不足 | `wif.tf` の `github_repository` 変数と GitHub リポジトリ名（`owner/repo`）が完全一致しているか確認。 |

---

## 4. 環境破棄（リソース完全削除）手順

検証完了後や不要になった際は、課金発生を完全に防ぐため Terraform 管理下の全リソースを削除します。

```bash
cd terraform
terraform destroy
```

※ Artifact Registry にプッシュ済みのコンテナイメージが残っていてリポジトリ削除がブロックされる場合は、先にイメージを削除してから再度 `terraform destroy` を実行します。
