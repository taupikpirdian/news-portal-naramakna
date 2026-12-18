#!/bin/bash
set -euo pipefail

trap 'echo "❌ Deployment failed. Check the error above; deployment did not complete." >&2' ERR

echo "🚀 Starting deployment..."

# Build image dulu (app masih jalan)

echo "🔨 Rebuilding Docker image (no cache)..."
docker compose build --no-cache app

# Recreate container tanpa mematikan service lain

echo "▶️  Restarting containers..."
docker compose up -d --no-deps --no-build app

echo "✅ Deployment complete!"
