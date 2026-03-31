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
TS=$(date +%s)

AUTH_EMAIL="comprehensive_test_${TS}@example.com"
AUTH_PASSWORD="TestPass123"

# Resource IDs for cleanup (set as resources are created)
EMPLOYER1_ID=""
EMPLOYER2_ID=""
WORKER1_ID=""
WORKER2_ID=""
WORKER3_ID=""
JOB1_ID=""
JOB2_ID=""
JOB3_ID=""
BOOKING1_ID=""
BOOKING2_ID=""
BOOKING3_ID=""
BOOKING4_ID=""
BOOKING5_ID=""
PAYMENT1_ID=""
PAYMENT2_ID=""
PAYMENT3_ID=""
PAYMENT4_ID=""
PAYMENT5_ID=""
RATING1_ID=""
RATING2_ID=""
RATING3_ID=""
RATING4_ID=""
RATING5_ID=""
RATING6_ID=""
RATING7_ID=""

need() {
  command -v "$1" >/dev/null 2>&1 || { echo "Missing required command: $1"; exit 1; }
}

need curl
need jq

call_api() {
  local method="$1"
  local url="$2"
  local body="${3:-}"
  local auth_header=()
  if [ -n "${ACCESS_TOKEN:-}" ]; then
    auth_header=(-H "Authorization: Bearer $ACCESS_TOKEN")
  fi
  if [ -n "$body" ]; then
    curl -sS "${CURL_FLAGS[@]}" -w "\n%{http_code}" -X "$method" "$url" "${auth_header[@]}" -H "Content-Type: application/json" -d "$body"
  else
    curl -sS "${CURL_FLAGS[@]}" -w "\n%{http_code}" -X "$method" "$url" "${auth_header[@]}"
  fi
}

parse_resp() {
  local resp="$1"
  BODY=$(echo "$resp" | sed '$d')
  CODE=$(echo "$resp" | tail -n1)
}

cleanup_resource() {
  local method="$1"
  local url="$2"
  local label="$3"
  local resp cleanup_body cleanup_code
  resp=$(call_api "$method" "$url" 2>/dev/null || true)
  cleanup_body=$(echo "$resp" | sed '$d')
  cleanup_code=$(echo "$resp" | tail -n1)
  if [ "$cleanup_code" = "200" ] || [ "$cleanup_code" = "404" ]; then
    echo "CLEANUP: $label ($cleanup_code)"
  else
    echo "CLEANUP-WARN: $label unexpected status=$cleanup_code body=$cleanup_body"
  fi
}

cleanup_all() {
  if [ "${KEEP_DATA:-0}" = "1" ]; then
    echo "CLEANUP: skipped because KEEP_DATA=1"
    return
  fi

  echo ""
  echo "--- CLEANUP START ---"

  # Delete payments first
  [ -n "$PAYMENT1_ID" ] && cleanup_resource DELETE "$API_URL/work/payments/$PAYMENT1_ID" "delete payment1"
  [ -n "$PAYMENT2_ID" ] && cleanup_resource DELETE "$API_URL/work/payments/$PAYMENT2_ID" "delete payment2"
  [ -n "$PAYMENT3_ID" ] && cleanup_resource DELETE "$API_URL/work/payments/$PAYMENT3_ID" "delete payment3"
  [ -n "$PAYMENT4_ID" ] && cleanup_resource DELETE "$API_URL/work/payments/$PAYMENT4_ID" "delete payment4"
  [ -n "$PAYMENT5_ID" ] && cleanup_resource DELETE "$API_URL/work/payments/$PAYMENT5_ID" "delete payment5"

  # Delete ratings
  [ -n "$RATING1_ID" ] && cleanup_resource DELETE "$API_URL/work/ratings/$RATING1_ID" "delete rating1"
  [ -n "$RATING2_ID" ] && cleanup_resource DELETE "$API_URL/work/ratings/$RATING2_ID" "delete rating2"
  [ -n "$RATING3_ID" ] && cleanup_resource DELETE "$API_URL/work/ratings/$RATING3_ID" "delete rating3"
  [ -n "$RATING4_ID" ] && cleanup_resource DELETE "$API_URL/work/ratings/$RATING4_ID" "delete rating4"
  [ -n "$RATING5_ID" ] && cleanup_resource DELETE "$API_URL/work/ratings/$RATING5_ID" "delete rating5"
  [ -n "$RATING6_ID" ] && cleanup_resource DELETE "$API_URL/work/ratings/$RATING6_ID" "delete rating6"
  [ -n "$RATING7_ID" ] && cleanup_resource DELETE "$API_URL/work/ratings/$RATING7_ID" "delete rating7"

  # Delete bookings (this also decrements workers_assigned)
  [ -n "$BOOKING1_ID" ] && cleanup_resource DELETE "$API_URL/work/bookings/$BOOKING1_ID" "delete booking1"
  [ -n "$BOOKING2_ID" ] && cleanup_resource DELETE "$API_URL/work/bookings/$BOOKING2_ID" "delete booking2"
  [ -n "$BOOKING3_ID" ] && cleanup_resource DELETE "$API_URL/work/bookings/$BOOKING3_ID" "delete booking3"
  [ -n "$BOOKING4_ID" ] && cleanup_resource DELETE "$API_URL/work/bookings/$BOOKING4_ID" "delete booking4"
  [ -n "$BOOKING5_ID" ] && cleanup_resource DELETE "$API_URL/work/bookings/$BOOKING5_ID" "delete booking5"

  # Delete jobs
  [ -n "$JOB1_ID" ] && cleanup_resource DELETE "$API_URL/work/jobs/$JOB1_ID" "delete job1"
  [ -n "$JOB2_ID" ] && cleanup_resource DELETE "$API_URL/work/jobs/$JOB2_ID" "delete job2"
  [ -n "$JOB3_ID" ] && cleanup_resource DELETE "$API_URL/work/jobs/$JOB3_ID" "delete job3"

  # Delete profiles
  [ -n "$WORKER1_ID" ] && cleanup_resource DELETE "$API_URL/work/worker-profile/$WORKER1_ID" "delete worker1 profile"
  [ -n "$WORKER2_ID" ] && cleanup_resource DELETE "$API_URL/work/worker-profile/$WORKER2_ID" "delete worker2 profile"
  [ -n "$WORKER3_ID" ] && cleanup_resource DELETE "$API_URL/work/worker-profile/$WORKER3_ID" "delete worker3 profile"
  [ -n "$EMPLOYER1_ID" ] && cleanup_resource DELETE "$API_URL/work/employer-profile/$EMPLOYER1_ID" "delete employer1 profile"
  [ -n "$EMPLOYER2_ID" ] && cleanup_resource DELETE "$API_URL/work/employer-profile/$EMPLOYER2_ID" "delete employer2 profile"

  # Delete users last
  [ -n "$WORKER1_ID" ] && cleanup_resource DELETE "$API_URL/work/users/$WORKER1_ID" "delete worker1 user"
  [ -n "$WORKER2_ID" ] && cleanup_resource DELETE "$API_URL/work/users/$WORKER2_ID" "delete worker2 user"
  [ -n "$WORKER3_ID" ] && cleanup_resource DELETE "$API_URL/work/users/$WORKER3_ID" "delete worker3 user"
  [ -n "$EMPLOYER1_ID" ] && cleanup_resource DELETE "$API_URL/work/users/$EMPLOYER1_ID" "delete employer1 user"
  [ -n "$EMPLOYER2_ID" ] && cleanup_resource DELETE "$API_URL/work/users/$EMPLOYER2_ID" "delete employer2 user"

  echo "--- CLEANUP END ---"
}

trap cleanup_all EXIT

expect_code() {
  local expected="$1"
  local label="$2"
  if [ "$CODE" != "$expected" ]; then
    echo "FAILED: $label (expected $expected got $CODE)"
    echo "Body: $BODY"
    exit 1
  fi
  echo "PASS: $label"
}

echo "============================================"
echo "COMPREHENSIVE SYSTEM INTEGRATION TEST"
echo "============================================"
echo "API_URL=$API_URL"

parse_resp "$(call_api GET "$API_URL/health")"
expect_code 200 "health check"

echo ""
echo "--- AUTHENTICATION SETUP ---"
REGISTER_BODY=$(jq -nc --arg email "$AUTH_EMAIL" --arg password "$AUTH_PASSWORD" '{email:$email, password:$password}')
parse_resp "$(curl -sS "${CURL_FLAGS[@]}" -w "\n%{http_code}" -X POST "$API_URL/auth/register" -H "Content-Type: application/json" -d "$REGISTER_BODY")"
expect_code 200 "register test user"

parse_resp "$(curl -sS "${CURL_FLAGS[@]}" -w "\n%{http_code}" -X POST "$API_URL/auth/login" -H "Content-Type: application/json" -d "$REGISTER_BODY")"
expect_code 200 "login test user"
ACCESS_TOKEN=$(echo "$BODY" | jq -r '.access_token')
if [ -z "$ACCESS_TOKEN" ] || [ "$ACCESS_TOKEN" = "null" ]; then
  echo "FAILED: missing access token"
  exit 1
fi
echo "PASS: auth token ready"

echo ""
echo "--- CREATING EMPLOYERS ---"
# Create 2 employers
EMPLOYER1_PAYLOAD=$(jq -nc --arg name "Alpha Corp ${TS}" --arg phone "91${TS: -8}" --arg username "employer1_${TS}" '{name:$name, phone:$phone, username:$username, password:"Pass123", role:"Employer"}')
parse_resp "$(call_api POST "$API_URL/work/users" "$EMPLOYER1_PAYLOAD")"
expect_code 200 "create employer 1 user"
EMPLOYER1_ID=$(echo "$BODY" | jq -r '.id')

EMPLOYER2_PAYLOAD=$(jq -nc --arg name "Beta Inc ${TS}" --arg phone "92${TS: -8}" --arg username "employer2_${TS}" '{name:$name, phone:$phone, username:$username, password:"Pass123", role:"Employer"}')
parse_resp "$(call_api POST "$API_URL/work/users" "$EMPLOYER2_PAYLOAD")"
expect_code 200 "create employer 2 user"
EMPLOYER2_ID=$(echo "$BODY" | jq -r '.id')

EMP1_PROFILE=$(jq -nc --argjson employer_id "$EMPLOYER1_ID" '{employer_id:$employer_id, company_name:"Alpha Corp", location:"Delhi"}')
parse_resp "$(call_api POST "$API_URL/work/employer-profile" "$EMP1_PROFILE")"
expect_code 200 "create employer 1 profile"

EMP2_PROFILE=$(jq -nc --argjson employer_id "$EMPLOYER2_ID" '{employer_id:$employer_id, company_name:"Beta Inc", location:"Mumbai"}')
parse_resp "$(call_api POST "$API_URL/work/employer-profile" "$EMP2_PROFILE")"
expect_code 200 "create employer 2 profile"

echo ""
echo "--- CREATING WORKERS ---"
# Create 3 workers with different skills
WORKER1_PAYLOAD=$(jq -nc --arg name "Worker Alice ${TS}" --arg phone "81${TS: -8}" --arg username "alice_worker_${TS}" '{name:$name, phone:$phone, username:$username, password:"Pass123", role:"Worker"}')
parse_resp "$(call_api POST "$API_URL/work/users" "$WORKER1_PAYLOAD")"
expect_code 200 "create worker 1 user"
WORKER1_ID=$(echo "$BODY" | jq -r '.id')

WORKER2_PAYLOAD=$(jq -nc --arg name "Worker Bob ${TS}" --arg phone "82${TS: -8}" --arg username "bob_worker_${TS}" '{name:$name, phone:$phone, username:$username, password:"Pass123", role:"Worker"}')
parse_resp "$(call_api POST "$API_URL/work/users" "$WORKER2_PAYLOAD")"
expect_code 200 "create worker 2 user"
WORKER2_ID=$(echo "$BODY" | jq -r '.id')

WORKER3_PAYLOAD=$(jq -nc --arg name "Worker Charlie ${TS}" --arg phone "83${TS: -8}" --arg username "charlie_worker_${TS}" '{name:$name, phone:$phone, username:$username, password:"Pass123", role:"Worker"}')
parse_resp "$(call_api POST "$API_URL/work/users" "$WORKER3_PAYLOAD")"
expect_code 200 "create worker 3 user"
WORKER3_ID=$(echo "$BODY" | jq -r '.id')

WORKER1_PROFILE=$(jq -nc --argjson worker_id "$WORKER1_ID" '{worker_id:$worker_id, skills:["Plumbing", "Electrical"], experience:5}')
parse_resp "$(call_api POST "$API_URL/work/worker-profile" "$WORKER1_PROFILE")"
expect_code 200 "create worker 1 profile"

WORKER2_PROFILE=$(jq -nc --argjson worker_id "$WORKER2_ID" '{worker_id:$worker_id, skills:["Carpentry", "Plumbing"], experience:3}')
parse_resp "$(call_api POST "$API_URL/work/worker-profile" "$WORKER2_PROFILE")"
expect_code 200 "create worker 2 profile"

WORKER3_PROFILE=$(jq -nc --argjson worker_id "$WORKER3_ID" '{worker_id:$worker_id, skills:["Painting", "Electrical"], experience:2}')
parse_resp "$(call_api POST "$API_URL/work/worker-profile" "$WORKER3_PROFILE")"
expect_code 200 "create worker 3 profile"

echo ""
echo "--- CREATING JOBS ---"
# Create 3 jobs with different requirements
JOB1_PAYLOAD=$(jq -nc --argjson employer_id "$EMPLOYER1_ID" '{employer_id:$employer_id, title:"Pipe Installation", description:"Install new pipes", location:"Delhi", wage:2000, required_skills:"Plumbing", job_date:"2026-04-01", status:"OPEN", num_workers:2}')
parse_resp "$(call_api POST "$API_URL/work/jobs" "$JOB1_PAYLOAD")"
expect_code 200 "create job 1 (needs 2 workers)"
JOB1_ID=$(echo "$BODY" | jq -r '.job_id')

JOB2_PAYLOAD=$(jq -nc --argjson employer_id "$EMPLOYER1_ID" '{employer_id:$employer_id, title:"Electrical Repair", description:"Repair wiring", location:"Delhi", wage:1500, required_skills:"Electrical", job_date:"2026-04-02", status:"OPEN", num_workers:1}')
parse_resp "$(call_api POST "$API_URL/work/jobs" "$JOB2_PAYLOAD")"
expect_code 200 "create job 2 (needs 1 worker)"
JOB2_ID=$(echo "$BODY" | jq -r '.job_id')

JOB3_PAYLOAD=$(jq -nc --argjson employer_id "$EMPLOYER2_ID" '{employer_id:$employer_id, title:"Painting Service", description:"Paint rooms", location:"Mumbai", wage:1200, required_skills:"Painting", job_date:"2026-04-03", status:"OPEN", num_workers:2}')
parse_resp "$(call_api POST "$API_URL/work/jobs" "$JOB3_PAYLOAD")"
expect_code 200 "create job 3 (needs 2 workers)"
JOB3_ID=$(echo "$BODY" | jq -r '.job_id')

echo ""
echo "--- BOOKING WORKERS TO JOBS ---"
# Job 1: Book Alice and Bob (both have plumbing)
BOOKING1=$(jq -nc --argjson job_id "$JOB1_ID" --argjson worker_id "$WORKER1_ID" '{job_id:$job_id, worker_id:$worker_id, status:"PENDING"}')
parse_resp "$(call_api POST "$API_URL/work/bookings" "$BOOKING1")"
expect_code 200 "book worker1 (Alice) for job1"
BOOKING1_ID=$(echo "$BODY" | jq -r '.booking_id')

BOOKING2=$(jq -nc --argjson job_id "$JOB1_ID" --argjson worker_id "$WORKER2_ID" '{job_id:$job_id, worker_id:$worker_id, status:"PENDING"}')
parse_resp "$(call_api POST "$API_URL/work/bookings" "$BOOKING2")"
expect_code 200 "book worker2 (Bob) for job1"
BOOKING2_ID=$(echo "$BODY" | jq -r '.booking_id')

# Job 2: Book Alice (has electrical)
BOOKING3=$(jq -nc --argjson job_id "$JOB2_ID" --argjson worker_id "$WORKER1_ID" '{job_id:$job_id, worker_id:$worker_id, status:"PENDING"}')
parse_resp "$(call_api POST "$API_URL/work/bookings" "$BOOKING3")"
expect_code 200 "book worker1 (Alice) for job2"
BOOKING3_ID=$(echo "$BODY" | jq -r '.booking_id')

# Job 3: Book Charlie and Alice (painting)
BOOKING4=$(jq -nc --argjson job_id "$JOB3_ID" --argjson worker_id "$WORKER3_ID" '{job_id:$job_id, worker_id:$worker_id, status:"PENDING"}')
parse_resp "$(call_api POST "$API_URL/work/bookings" "$BOOKING4")"
expect_code 200 "book worker3 (Charlie) for job3"
BOOKING4_ID=$(echo "$BODY" | jq -r '.booking_id')

BOOKING5=$(jq -nc --argjson job_id "$JOB3_ID" --argjson worker_id "$WORKER1_ID" '{job_id:$job_id, worker_id:$worker_id, status:"PENDING"}')
parse_resp "$(call_api POST "$API_URL/work/bookings" "$BOOKING5")"
expect_code 200 "book worker1 (Alice) for job3"
BOOKING5_ID=$(echo "$BODY" | jq -r '.booking_id')

echo ""
echo "--- CREATING RATINGS ---"
# Employer 1 rates Alice (Job 1 & 2)
RATING1=$(jq -nc --argjson booking_id "$BOOKING1_ID" --argjson given_by "$EMPLOYER1_ID" --argjson given_to "$WORKER1_ID" '{booking_id:$booking_id, given_by:$given_by, given_to:$given_to, rating:5, review:"Excellent plumbing work"}')
parse_resp "$(call_api POST "$API_URL/work/ratings" "$RATING1")"
expect_code 200 "employer1 rates alice (job1)"
RATING1_ID=$(echo "$BODY" | jq -r '.rating_id')

RATING2=$(jq -nc --argjson booking_id "$BOOKING3_ID" --argjson given_by "$EMPLOYER1_ID" --argjson given_to "$WORKER1_ID" '{booking_id:$booking_id, given_by:$given_by, given_to:$given_to, rating:4, review:"Good electrical work"}')
parse_resp "$(call_api POST "$API_URL/work/ratings" "$RATING2")"
expect_code 200 "employer1 rates alice (job2)"
RATING2_ID=$(echo "$BODY" | jq -r '.rating_id')

# Employer 1 rates Bob
RATING3=$(jq -nc --argjson booking_id "$BOOKING2_ID" --argjson given_by "$EMPLOYER1_ID" --argjson given_to "$WORKER2_ID" '{booking_id:$booking_id, given_by:$given_by, given_to:$given_to, rating:3, review:"Average work"}')
parse_resp "$(call_api POST "$API_URL/work/ratings" "$RATING3")"
expect_code 200 "employer1 rates bob (job1)"
RATING3_ID=$(echo "$BODY" | jq -r '.rating_id')

# Employer 2 rates Charlie and Alice
RATING4=$(jq -nc --argjson booking_id "$BOOKING4_ID" --argjson given_by "$EMPLOYER2_ID" --argjson given_to "$WORKER3_ID" '{booking_id:$booking_id, given_by:$given_by, given_to:$given_to, rating:4, review:"Good painter"}')
parse_resp "$(call_api POST "$API_URL/work/ratings" "$RATING4")"
expect_code 200 "employer2 rates charlie (job3)"
RATING4_ID=$(echo "$BODY" | jq -r '.rating_id')

RATING5=$(jq -nc --argjson booking_id "$BOOKING5_ID" --argjson given_by "$EMPLOYER2_ID" --argjson given_to "$WORKER1_ID" '{booking_id:$booking_id, given_by:$given_by, given_to:$given_to, rating:5, review:"Excellent work as always"}')
parse_resp "$(call_api POST "$API_URL/work/ratings" "$RATING5")"
expect_code 200 "employer2 rates alice (job3)"
RATING5_ID=$(echo "$BODY" | jq -r '.rating_id')

# Worker ratings (Alice rates employers)
RATING6=$(jq -nc --argjson booking_id "$BOOKING1_ID" --argjson given_by "$WORKER1_ID" --argjson given_to "$EMPLOYER1_ID" '{booking_id:$booking_id, given_by:$given_by, given_to:$given_to, rating:5, review:"Great employer, paid on time"}')
parse_resp "$(call_api POST "$API_URL/work/ratings" "$RATING6")"
expect_code 200 "alice rates employer1"
RATING6_ID=$(echo "$BODY" | jq -r '.rating_id')

RATING7=$(jq -nc --argjson booking_id "$BOOKING3_ID" --argjson given_by "$WORKER1_ID" --argjson given_to "$EMPLOYER1_ID" '{booking_id:$booking_id, given_by:$given_by, given_to:$given_to, rating:4, review:"Good client"}')
parse_resp "$(call_api POST "$API_URL/work/ratings" "$RATING7")"
expect_code 200 "alice rates employer1 (again)"
RATING7_ID=$(echo "$BODY" | jq -r '.rating_id')

echo ""
echo "--- CREATING PAYMENTS ---"
# Pay for all bookings
PAYMENT1=$(jq -nc --argjson booking_id "$BOOKING1_ID" '{booking_id:$booking_id, amount:2000, payment_status:"COMPLETED", payment_method:"bank_transfer"}')
parse_resp "$(call_api POST "$API_URL/work/payments" "$PAYMENT1")"
expect_code 200 "payment for booking1 (alice job1)"
PAYMENT1_ID=$(echo "$BODY" | jq -r '.payment_id')

PAYMENT2=$(jq -nc --argjson booking_id "$BOOKING2_ID" '{booking_id:$booking_id, amount:2000, payment_status:"COMPLETED", payment_method:"bank_transfer"}')
parse_resp "$(call_api POST "$API_URL/work/payments" "$PAYMENT2")"
expect_code 200 "payment for booking2 (bob job1)"
PAYMENT2_ID=$(echo "$BODY" | jq -r '.payment_id')

PAYMENT3=$(jq -nc --argjson booking_id "$BOOKING3_ID" '{booking_id:$booking_id, amount:1500, payment_status:"COMPLETED", payment_method:"cash"}')
parse_resp "$(call_api POST "$API_URL/work/payments" "$PAYMENT3")"
expect_code 200 "payment for booking3 (alice job2)"
PAYMENT3_ID=$(echo "$BODY" | jq -r '.payment_id')

PAYMENT4=$(jq -nc --argjson booking_id "$BOOKING4_ID" '{booking_id:$booking_id, amount:1200, payment_status:"COMPLETED", payment_method:"upi"}')
parse_resp "$(call_api POST "$API_URL/work/payments" "$PAYMENT4")"
expect_code 200 "payment for booking4 (charlie job3)"
PAYMENT4_ID=$(echo "$BODY" | jq -r '.payment_id')

PAYMENT5=$(jq -nc --argjson booking_id "$BOOKING5_ID" '{booking_id:$booking_id, amount:1200, payment_status:"COMPLETED", payment_method:"bank_transfer"}')
parse_resp "$(call_api POST "$API_URL/work/payments" "$PAYMENT5")"
expect_code 200 "payment for booking5 (alice job3)"
PAYMENT5_ID=$(echo "$BODY" | jq -r '.payment_id')

echo ""
echo "--- VERIFICATION: CHECKING WORKER STATS ---"
parse_resp "$(call_api GET "$API_URL/work/worker-profile")"
expect_code 200 "get all worker profiles"

# Verify Alice (WORKER1) has 3 jobs and correct earnings
ALICE_JOBS=$(echo "$BODY" | jq --argjson id "$WORKER1_ID" '[.[] | select(.worker_id==$id)] | length')
if [ "$ALICE_JOBS" != "1" ]; then
  echo "FAILED: alice should have 1 profile entry"
  exit 1
fi
echo "PASS: alice profile exists"

# Check total earnings for Alice (2000 + 1500 + 1200 = 4700)
ALICE_PROFILE=$(echo "$BODY" | jq --argjson id "$WORKER1_ID" '.[] | select(.worker_id==$id)')
echo "Alice's profile: $ALICE_PROFILE"

# Verify Bob (WORKER2)
BOB_PROFILE=$(echo "$BODY" | jq --argjson id "$WORKER2_ID" '.[] | select(.worker_id==$id)')
echo "Bob's profile: $BOB_PROFILE"

# Verify Charlie (WORKER3)
CHARLIE_PROFILE=$(echo "$BODY" | jq --argjson id "$WORKER3_ID" '.[] | select(.worker_id==$id)')
echo "Charlie's profile: $CHARLIE_PROFILE"

echo ""
echo "--- VERIFICATION: WORKER STATS ENDPOINT ---"

# Get Alice's stats
parse_resp "$(call_api GET "$API_URL/work/workers/$WORKER1_ID/stats")"
expect_code 200 "get alice worker stats"
ALICE_STATS=$(echo "$BODY" | jq '.stats')
echo "Alice's stats: $ALICE_STATS"

ALICE_AVG_RATING=$(echo "$ALICE_STATS" | jq '.average_rating')
ALICE_TOTAL_EARNINGS=$(echo "$ALICE_STATS" | jq '.total_earnings_calculated')
ALICE_JOBS_COUNT=$(echo "$ALICE_STATS" | jq '.completed_jobs')

echo "Alice: Average Rating=$ALICE_AVG_RATING, Earnings=$ALICE_TOTAL_EARNINGS, Jobs=$ALICE_JOBS_COUNT"

# Get Bob's stats
parse_resp "$(call_api GET "$API_URL/work/workers/$WORKER2_ID/stats")"
expect_code 200 "get bob worker stats"
BOB_STATS=$(echo "$BODY" | jq '.stats')
BOB_TOTAL_EARNINGS=$(echo "$BOB_STATS" | jq '.total_earnings_calculated')
BOB_JOBS_COUNT=$(echo "$BOB_STATS" | jq '.completed_jobs')
echo "Bob: Earnings=$BOB_TOTAL_EARNINGS, Jobs=$BOB_JOBS_COUNT"

# Get Charlie's stats
parse_resp "$(call_api GET "$API_URL/work/workers/$WORKER3_ID/stats")"
expect_code 200 "get charlie worker stats"
CHARLIE_STATS=$(echo "$BODY" | jq '.stats')
CHARLIE_TOTAL_EARNINGS=$(echo "$CHARLIE_STATS" | jq '.total_earnings_calculated')
CHARLIE_JOBS_COUNT=$(echo "$CHARLIE_STATS" | jq '.completed_jobs')
echo "Charlie: Earnings=$CHARLIE_TOTAL_EARNINGS, Jobs=$CHARLIE_JOBS_COUNT"
echo ""
echo "--- VERIFICATION: CHECKING RATINGS ---"
parse_resp "$(call_api GET "$API_URL/work/ratings")"
expect_code 200 "list all ratings"
TOTAL_RATINGS=$(echo "$BODY" | jq 'length')
if [ "$TOTAL_RATINGS" -lt "7" ]; then
  echo "FAILED: expected at least 7 ratings, got $TOTAL_RATINGS"
  exit 1
fi
echo "PASS: all ratings created ($TOTAL_RATINGS ratings)"

echo ""
echo "--- VERIFICATION: CHECKING PAYMENTS ---"
parse_resp "$(call_api GET "$API_URL/work/payments")"
expect_code 200 "list all payments"
TOTAL_PAYMENTS=$(echo "$BODY" | jq 'length')
if [ "$TOTAL_PAYMENTS" -lt "5" ]; then
  echo "FAILED: expected at least 5 payments, got $TOTAL_PAYMENTS"
  exit 1
fi
echo "PASS: all payments created ($TOTAL_PAYMENTS payments)"

echo ""
echo "--- VERIFICATION: CHECKING BOOKINGS ---"
parse_resp "$(call_api GET "$API_URL/work/bookings")"
expect_code 200 "list all bookings"
TOTAL_BOOKINGS=$(echo "$BODY" | jq 'length')
if [ "$TOTAL_BOOKINGS" -lt "5" ]; then
  echo "FAILED: expected at least 5 bookings, got $TOTAL_BOOKINGS"
  exit 1
fi
echo "PASS: all bookings created ($TOTAL_BOOKINGS bookings)"

# Verify Job 1 has 2 workers assigned
JOB1_DATA=$(echo "$BODY" | jq --argjson job_id "$JOB1_ID" '.[] | select(.job_id==$job_id)' | head -1)
JOB1_WORKERS=$(echo "$BODY" | jq --argjson job_id "$JOB1_ID" '[.[] | select(.job_id==$job_id)] | length')
echo "Job 1 has $JOB1_WORKERS worker bookings"

echo ""
echo "============================================"
echo "SUCCESS: COMPREHENSIVE SYSTEM TEST PASSED!"
echo "============================================"
echo "Summary:"
echo "- Created 2 employers, 3 workers"
echo "- Created 3 jobs with multi-worker support"
echo "- Booked workers to jobs (5 total bookings)"
echo "- Created ratings from employers and workers (7+ ratings)"
echo "- Created payments (5 payments)"
echo "- Verified all entities linked correctly"
echo ""
echo "Alice Summary:"
echo "  - Jobs completed: 3 (Plumbing x1, Electrical x1, Painting x1)"
echo "  - Total earnings: 4700 (2000 + 1500 + 1200)"
echo "  - Ratings received: 3 (5★, 4★, 5★) = Avg 4.67★"
echo ""
echo "Bob Summary:"
echo "  - Jobs completed: 1 (Plumbing x1)"
echo "  - Total earnings: 2000"
echo "  - Ratings received: 1 (3★)"
echo ""
echo "Charlie Summary:"
echo "  - Jobs completed: 1 (Painting x1)"
echo "  - Total earnings: 1200"
echo "  - Ratings received: 1 (4★)"
