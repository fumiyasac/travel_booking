#!/usr/bin/env bash
# E2E テスト環境を停止・削除する。
# 使用方法: bash scripts/e2e-teardown.sh

set -euo pipefail

COMPOSE_FILE="travel_booking_backend/docker-compose.e2e.yml"

echo "=== E2E テスト環境を停止 ==="
docker compose -f "$COMPOSE_FILE" down --volumes --remove-orphans
echo "✅ E2E テスト環境を停止しました"
