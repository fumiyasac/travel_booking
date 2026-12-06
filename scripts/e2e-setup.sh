#!/usr/bin/env bash
# E2E テスト環境を起動し、マイグレーションとシードデータ投入を行う。
# 使用方法: bash scripts/e2e-setup.sh
# 前提: Docker Desktop が起動していること

set -euo pipefail

COMPOSE_FILE="travel_booking_backend/docker-compose.e2e.yml"
E2E_DB_URL="mysql://root:password@127.0.0.1:3307/travel_booking_e2e"

echo "=== E2E テスト環境セットアップ ==="

# ── 1. Docker コンテナ起動 ───────────────────────────────────────
echo "[1/4] Docker Compose でコンテナを起動..."
docker compose -f "$COMPOSE_FILE" up -d --build

# ── 2. MySQL ヘルスチェック待機 ──────────────────────────────────
echo "[2/4] MySQL の準備完了を待機中..."
RETRIES=30
until docker exec travel_booking_mysql_e2e mysqladmin ping -h localhost -u root -ppassword --silent 2>/dev/null; do
  RETRIES=$((RETRIES - 1))
  if [ "$RETRIES" -le 0 ]; then
    echo "ERROR: MySQL の起動タイムアウト"
    exit 1
  fi
  echo "  待機中... (残り ${RETRIES} 回)"
  sleep 2
done
echo "  MySQL 起動確認"

# ── 3. マイグレーション ──────────────────────────────────────────
echo "[3/4] DB マイグレーションを実行..."
cd travel_booking_backend
DATABASE_URL="$E2E_DB_URL" npx prisma migrate deploy
cd ..

# ── 4. E2E シードデータ投入 ──────────────────────────────────────
echo "[4/4] E2E シードデータを投入..."
cd travel_booking_backend
DATABASE_URL="$E2E_DB_URL" npx ts-node prisma/seed.e2e.ts
cd ..

# ── 5. バックエンド起動確認 ──────────────────────────────────────
echo "[5/5] バックエンドの起動確認..."
RETRIES=20
until curl -s http://localhost:4001/health | grep -q '"status"' 2>/dev/null; do
  RETRIES=$((RETRIES - 1))
  if [ "$RETRIES" -le 0 ]; then
    echo "ERROR: バックエンドの起動タイムアウト"
    exit 1
  fi
  echo "  バックエンド待機中... (残り ${RETRIES} 回)"
  sleep 3
done

echo ""
echo "✅ E2E テスト環境の準備が完了しました"
echo "   GraphQL: http://localhost:4001/graphql"
echo ""
echo "次のステップ:"
echo "  E2E テスト実行: dart run melos run test:e2e"
echo "  環境停止:       bash scripts/e2e-teardown.sh"
