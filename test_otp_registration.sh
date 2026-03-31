#!/bin/bash

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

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

TEST_EMAIL="test_otp_$(date +%Y%m%d_%H%M%S_%N)@example.com"
TEST_PASSWORD="TestPassword123!"
WORK_ROLE="${WORK_ROLE:-Worker}"

if [ "$WORK_ROLE" != "Worker" ] && [ "$WORK_ROLE" != "Employer" ]; then
  echo -e "${RED}❌ WORK_ROLE must be Worker or Employer${NC}"
  exit 1
fi

echo -e "${BLUE}=========================================${NC}"
echo -e "${BLUE}  OTP Registration Flow Test${NC}"
echo -e "${BLUE}=========================================${NC}\n"

# Step 1: Send OTP
echo -e "${YELLOW}[STEP 1]${NC} Sending OTP to $TEST_EMAIL..."
OTP_RESPONSE=$(curl -s -X POST "$API_URL/auth/send-otp" \
  -H "Content-Type: application/json" \
  -d "{\"email\": \"$TEST_EMAIL\"}")

echo -e "${BLUE}Response:${NC}"
echo "$OTP_RESPONSE" | jq . 2>/dev/null || echo "$OTP_RESPONSE"
echo ""

# Stop early if send-otp failed (for example: email already registered)
if echo "$OTP_RESPONSE" | grep -q '"detail"'; then
  echo -e "${RED}❌ send-otp failed. Use a new email and try again.${NC}"
  exit 1
fi

# Extract OTP from console output (for development mode)
echo -e "${YELLOW}[INFO]${NC} Check console/logs for OTP (format: 📧 OTP EMAIL TO $TEST_EMAIL: XXXXXX)"
echo -e "${YELLOW}[PROMPT]${NC} Enter the 6-digit OTP you received:"
read -r OTP

if [ -z "$OTP" ]; then
  echo -e "${RED}❌ OTP not provided, exiting...${NC}"
  exit 1
fi

echo ""

# Step 2: Verify OTP and Register
echo -e "${YELLOW}[STEP 2]${NC} Verifying OTP and registering user..."
REGISTER_RESPONSE=$(curl -s -X POST "$API_URL/auth/verify-otp-register" \
  -H "Content-Type: application/json" \
  -d "{
    \"email\": \"$TEST_EMAIL\",
    \"otp\": \"$OTP\",
    \"password\": \"$TEST_PASSWORD\"
  }")

echo -e "${BLUE}Response:${NC}"
echo "$REGISTER_RESPONSE" | jq . 2>/dev/null || echo "$REGISTER_RESPONSE"
echo ""

# Check if registration was successful
if echo "$REGISTER_RESPONSE" | grep -q "registered successfully"; then
  echo -e "${GREEN}✅ Registration successful!${NC}\n"
  
  # Step 3: Login
  echo -e "${YELLOW}[STEP 3]${NC} Testing login with registered account..."
  LOGIN_RESPONSE=$(curl -s -X POST "$API_URL/auth/login" \
    -H "Content-Type: application/json" \
    -d "{
      \"email\": \"$TEST_EMAIL\",
      \"password\": \"$TEST_PASSWORD\"
    }")
  
  echo -e "${BLUE}Response:${NC}"
  echo "$LOGIN_RESPONSE" | jq . 2>/dev/null || echo "$LOGIN_RESPONSE"
  echo ""
  
  # Extract tokens
  ACCESS_TOKEN=$(echo "$LOGIN_RESPONSE" | jq -r '.access_token' 2>/dev/null)
  
  if [ -n "$ACCESS_TOKEN" ] && [ "$ACCESS_TOKEN" != "null" ]; then
    echo -e "${GREEN}✅ Login successful!${NC}"
    echo -e "${BLUE}Access Token:${NC} ${ACCESS_TOKEN:0:20}..."
    echo ""

    # Step 4: Create work user with access token
    echo -e "${YELLOW}[STEP 4]${NC} Creating $WORK_ROLE in /work/users using access token..."
    UNIQUE_SUFFIX="$(date +%s%N)"
    WORK_USER_RESPONSE=$(curl -s -X POST "$API_URL/work/users" \
      -H "Content-Type: application/json" \
      -H "Authorization: Bearer $ACCESS_TOKEN" \
      -d "{
        \"name\": \"OTP Test User\",
        \"phone\": \"9999$UNIQUE_SUFFIX\",
        \"username\": \"otp_user_$UNIQUE_SUFFIX\",
        \"password\": \"$TEST_PASSWORD\",
        \"role\": \"$WORK_ROLE\"
      }")

    echo -e "${BLUE}Response:${NC}"
    echo "$WORK_USER_RESPONSE" | jq . 2>/dev/null || echo "$WORK_USER_RESPONSE"
    echo ""

    if echo "$WORK_USER_RESPONSE" | grep -q '"id"'; then
      CREATED_WORK_USER_ID=$(echo "$WORK_USER_RESPONSE" | jq -r '.id' 2>/dev/null)
      echo -e "${GREEN}✅ /work/users success!${NC} Created id: ${CREATED_WORK_USER_ID:-unknown}"
      echo ""
    else
      echo -e "${RED}❌ /work/users failed${NC}"
      echo ""
    fi
  else
    echo -e "${RED}❌ Login failed${NC}"
  fi
else
  echo -e "${RED}❌ Registration failed${NC}"
fi

echo -e "${BLUE}=========================================${NC}"
echo -e "${BLUE}  Test Complete${NC}"
echo -e "${BLUE}=========================================${NC}"
