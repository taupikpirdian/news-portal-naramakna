#!/bin/sh
set -eu

trap 'status=$?; if [ "$status" -ne 0 ]; then echo "❌ Deployment failed. Check the error above; deployment did not complete." >&2; fi' 0

echo "🚀 Starting deployment..."

# Build image dulu (app masih jalan)

echo "🔨 Building Docker image (cache enabled unless overridden)..."
# Forward optional build flags, e.g. sh deploy.sh --no-cache --pull.
docker compose build "$@" app

# Recreate container tanpa mematikan service lain

echo "▶️  Restarting containers..."
docker compose up -d --no-deps --no-build app

echo "✅ Deployment complete!"
