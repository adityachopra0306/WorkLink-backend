#!/bin/bash

set -euo pipefail

DEFAULT_URLS=("http://127.0.0.1:8000" "http://localhost:8000" "http://192.168.1.2:8000")

discover_api_url() {
  local candidates=()
  if [ -n "${API_URL:-}" ]; then
    candidates+=("$API_URL")
  fi
  candidates+=("${DEFAULT_URLS[@]}")

  local url code
  for url in "${candidates[@]}"; do
    code=$(curl -s --connect-timeout 3 --max-time 6 -o /dev/null -w "%{http_code}" "$url/health" || true)
    if [ "$code" = "200" ]; then
      echo "$url"
      return 0
    fi
  done

  return 1
}

API_URL="$(discover_api_url || true)"
if [ -z "$API_URL" ]; then
  echo "ERROR: Could not reach API on any known URL."
  echo "Tried: ${DEFAULT_URLS[*]} and API_URL env override (if set)."
  echo "Tip for PowerShell server: uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload"
  exit 1
fi

CURL_FLAGS=(--connect-timeout 3 --max-time 12)
EMAIL="testuser$(date +%s)@example.com"
PASSWORD="TestPass123"
echo "=========================================="
echo "API Testing Script"
echo "=========================================="
echo ""

# 1. Health Check with verbose output
echo "1. Testing server connectivity to $API_URL..."
HEALTH_RESPONSE=$(curl -sS "${CURL_FLAGS[@]}" -w "\n%{http_code}" -X GET "$API_URL/health")
HTTP_CODE=$(echo "$HEALTH_RESPONSE" | tail -n1)
HEALTH_BODY=$(echo "$HEALTH_RESPONSE" | sed '$d')

echo "HTTP Code: $HTTP_CODE"
echo "Response: $HEALTH_BODY"

if [ "$HTTP_CODE" != "200" ]; then
  echo "ERROR: Server not responding on $API_URL (HTTP $HTTP_CODE)"
  echo "Try:"
  echo "  1. Check server is running: uvicorn app.main:app --reload"
  echo "  2. If still failing, use Windows IP instead: 192.168.x.x:8000"
  exit 1
fi

echo ""
echo ""

# 2. Register User
echo "2. Registering user..."
REGISTER_RESPONSE=$(curl -sS "${CURL_FLAGS[@]}" -X POST "$API_URL/auth/register" \
  -H "Content-Type: application/json" \
  -d "{\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}")

echo "Raw response: $REGISTER_RESPONSE"
echo "$REGISTER_RESPONSE" | jq . 2>/dev/null || echo "Register response (not JSON)"
echo ""
echo ""

# 3. Login User
echo "3. Logging in..."
LOGIN_RESPONSE=$(curl -sS "${CURL_FLAGS[@]}" -X POST "$API_URL/auth/login" \
  -H "Content-Type: application/json" \
  -d "{\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}")

echo "Raw response: $LOGIN_RESPONSE"
echo "$LOGIN_RESPONSE" | jq . 2>/dev/null || echo "Login response (not JSON)"

ACCESS_TOKEN=$(echo "$LOGIN_RESPONSE" | jq -r '.access_token')
REFRESH_TOKEN=$(echo "$LOGIN_RESPONSE" | jq -r '.refresh_token')

if [ "$ACCESS_TOKEN" = "null" ] || [ -z "$ACCESS_TOKEN" ]; then
  echo "Failed to extract access token!"
  exit 1
fi

echo ""
echo "Access Token: ${ACCESS_TOKEN:0:50}..."
echo "Refresh Token: ${REFRESH_TOKEN:0:50}..."
echo ""
echo ""

# 4. Get Profile with Access Token
echo "4. Getting user profile with access token..."
curl -sS "${CURL_FLAGS[@]}" -X GET "$API_URL/user/profile" \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" | jq .
echo ""
echo ""

# 5. Change Password
echo "5. Changing password..."
CHANGE_PASS_RESPONSE=$(curl -sS "${CURL_FLAGS[@]}" -X POST "$API_URL/user/change-password" \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d "{\"old_password\":\"$PASSWORD\",\"new_password\":\"NewTestPass456\"}")

echo "$CHANGE_PASS_RESPONSE" | jq . || echo "Password change response"
echo ""
echo ""

echo "=========================================="
echo "Test Complete!"
echo "=========================================="