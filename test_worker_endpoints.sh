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

AUTH_EMAIL="worktest_worker_${TS}@example.com"
AUTH_PASSWORD="TestPass123"

EMPLOYER_USERNAME="employer_for_worker_${TS}"
EMPLOYER_PHONE="93${TS: -8}"
WORKER_USERNAME="worker_${TS}"
WORKER_PHONE="83${TS: -8}"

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

echo "== Worker endpoint test =="
echo "API_URL=$API_URL"

parse_resp "$(call_api GET "$API_URL/health")"
expect_code 200 "health"

echo "Bootstrapping auth token..."
REGISTER_BODY=$(jq -nc --arg email "$AUTH_EMAIL" --arg password "$AUTH_PASSWORD" '{email:$email, password:$password}')
parse_resp "$(curl -sS "${CURL_FLAGS[@]}" -w "\n%{http_code}" -X POST "$API_URL/auth/register" -H "Content-Type: application/json" -d "$REGISTER_BODY")"
expect_code 200 "register auth user"

parse_resp "$(curl -sS "${CURL_FLAGS[@]}" -w "\n%{http_code}" -X POST "$API_URL/auth/login" -H "Content-Type: application/json" -d "$REGISTER_BODY")"
expect_code 200 "login auth user"
ACCESS_TOKEN=$(echo "$BODY" | jq -r '.access_token')
if [ -z "$ACCESS_TOKEN" ] || [ "$ACCESS_TOKEN" = "null" ]; then
  echo "FAILED: missing access token"
  exit 1
fi
echo "PASS: auth token ready"

EMP_PAYLOAD=$(jq -nc \
  --arg name "Employer $TS" \
  --arg phone "$EMPLOYER_PHONE" \
  --arg username "$EMPLOYER_USERNAME" \
  '{name:$name, phone:$phone, username:$username, password:"Pass123", role:"Employer"}')
parse_resp "$(call_api POST "$API_URL/work/users" "$EMP_PAYLOAD")"
expect_code 200 "create helper employer"
EMPLOYER_ID=$(echo "$BODY" | jq -r '.id')

EMP_PROFILE_PAYLOAD=$(jq -nc --argjson employer_id "$EMPLOYER_ID" '{employer_id:$employer_id, company_name:"Work Co", location:"Delhi", rating:0, total_jobs_posted:0}')
parse_resp "$(call_api POST "$API_URL/work/employer-profile" "$EMP_PROFILE_PAYLOAD")"
expect_code 200 "create helper employer profile"

JOB_PAYLOAD=$(jq -nc --argjson employer_id "$EMPLOYER_ID" '{employer_id:$employer_id, title:"Electrician needed", description:"Fan repair", location:"Delhi", wage:900, required_skills:"Electrical", job_date:"2026-03-30", status:"OPEN", num_workers:1}')
parse_resp "$(call_api POST "$API_URL/work/jobs" "$JOB_PAYLOAD")"
expect_code 200 "create helper job with 1 worker slot"
JOB_ID=$(echo "$BODY" | jq -r '.job_id')

WORKER_PAYLOAD=$(jq -nc \
  --arg name "Worker $TS" \
  --arg phone "$WORKER_PHONE" \
  --arg username "$WORKER_USERNAME" \
  '{name:$name, phone:$phone, username:$username, password:"Pass123", role:"Worker"}')
parse_resp "$(call_api POST "$API_URL/work/users" "$WORKER_PAYLOAD")"
expect_code 200 "create worker user"
WORKER_ID=$(echo "$BODY" | jq -r '.id')

parse_resp "$(call_api GET "$API_URL/work/users")"
expect_code 200 "list users"
echo "$BODY" | jq -e --argjson id "$WORKER_ID" '.[] | select(.id==$id and .role=="Worker")' >/dev/null || {
  echo "FAILED: worker user role/id consistency check"
  exit 1
}
echo "PASS: worker role/id consistency"

WORKER_PROFILE_PAYLOAD=$(jq -nc --argjson worker_id "$WORKER_ID" '{worker_id:$worker_id, skills:["Electrical", "Plumbing"], experience:4, availability:1, rating:0, total_jobs:0}')
parse_resp "$(call_api POST "$API_URL/work/worker-profile" "$WORKER_PROFILE_PAYLOAD")"
expect_code 200 "create worker profile"

parse_resp "$(call_api GET "$API_URL/work/worker-profile")"
expect_code 200 "list worker profile"
echo "$BODY" | jq -e --argjson id "$WORKER_ID" '.[] | select(.worker_id==$id)' >/dev/null || {
  echo "FAILED: worker_profile not found for worker_id=$WORKER_ID"
  exit 1
}
echo "PASS: worker_profile linked"

parse_resp "$(call_api GET "$API_URL/work/workers/search?skill=Electrical")"
expect_code 200 "search workers by skill"
echo "$BODY" | jq -e --argjson id "$WORKER_ID" '.[] | select(.profile.worker_id==$id and (.profile.skills | index("Electrical")))' >/dev/null || {
  echo "FAILED: worker not found in search results for Electrical skill"
  exit 1
}
echo "PASS: worker search by skill works"

BOOKING_PAYLOAD=$(jq -nc --argjson job_id "$JOB_ID" --argjson worker_id "$WORKER_ID" '{job_id:$job_id, worker_id:$worker_id, status:"PENDING"}')
parse_resp "$(call_api POST "$API_URL/work/bookings" "$BOOKING_PAYLOAD")"
expect_code 200 "create booking"
BOOKING_ID=$(echo "$BODY" | jq -r '.booking_id')

parse_resp "$(call_api GET "$API_URL/work/bookings")"
expect_code 200 "list bookings"
echo "$BODY" | jq -e --argjson booking_id "$BOOKING_ID" --argjson worker_id "$WORKER_ID" --argjson job_id "$JOB_ID" '.[] | select(.booking_id==$booking_id and .worker_id==$worker_id and .job_id==$job_id)' >/dev/null || {
  echo "FAILED: booking does not map to worker and job"
  exit 1
}
echo "PASS: booking linked to worker and job"

RATING_PAYLOAD=$(jq -nc --argjson booking_id "$BOOKING_ID" --argjson given_by "$WORKER_ID" --argjson given_to "$EMPLOYER_ID" '{booking_id:$booking_id, given_by:$given_by, given_to:$given_to, rating:4, review:"Good client"}')
parse_resp "$(call_api POST "$API_URL/work/ratings" "$RATING_PAYLOAD")"
expect_code 200 "create rating (worker perspective)"

PAYMENT_PAYLOAD=$(jq -nc --argjson booking_id "$BOOKING_ID" '{booking_id:$booking_id, amount:900, payment_status:"PENDING", payment_method:"upi"}')
parse_resp "$(call_api POST "$API_URL/work/payments" "$PAYMENT_PAYLOAD")"
expect_code 200 "create payment"
PAYMENT_ID=$(echo "$BODY" | jq -r '.payment_id')

parse_resp "$(call_api GET "$API_URL/work/ratings")"
expect_code 200 "list ratings"
RATING_ID=$(echo "$BODY" | jq -r --argjson booking_id "$BOOKING_ID" --argjson given_by "$WORKER_ID" --argjson given_to "$EMPLOYER_ID" '.[] | select(.booking_id==$booking_id and .given_by==$given_by and .given_to==$given_to) | .rating_id' | head -n1)
if [ -z "$RATING_ID" ] || [ "$RATING_ID" = "null" ]; then
  echo "FAILED: rating not found for delete"
  exit 1
fi

parse_resp "$(call_api DELETE "$API_URL/work/payments/$PAYMENT_ID")"
expect_code 200 "delete payment"

parse_resp "$(call_api DELETE "$API_URL/work/payments/$PAYMENT_ID")"
expect_code 404 "delete payment again returns not found"

parse_resp "$(call_api DELETE "$API_URL/work/ratings/$RATING_ID")"
expect_code 200 "delete rating"

parse_resp "$(call_api DELETE "$API_URL/work/ratings/$RATING_ID")"
expect_code 404 "delete rating again returns not found"

parse_resp "$(call_api DELETE "$API_URL/work/bookings/$BOOKING_ID")"
expect_code 200 "delete booking"

parse_resp "$(call_api DELETE "$API_URL/work/bookings/$BOOKING_ID")"
expect_code 404 "delete booking again returns not found"

parse_resp "$(call_api DELETE "$API_URL/work/worker-profile/$WORKER_ID")"
expect_code 200 "delete worker profile"

parse_resp "$(call_api DELETE "$API_URL/work/worker-profile/$WORKER_ID")"
expect_code 404 "delete worker profile again returns not found"

parse_resp "$(call_api DELETE "$API_URL/work/jobs/$JOB_ID")"
expect_code 200 "delete helper job"

parse_resp "$(call_api DELETE "$API_URL/work/jobs/$JOB_ID")"
expect_code 404 "delete helper job again returns not found"

parse_resp "$(call_api DELETE "$API_URL/work/employer-profile/$EMPLOYER_ID")"
expect_code 200 "delete helper employer profile"

parse_resp "$(call_api DELETE "$API_URL/work/employer-profile/$EMPLOYER_ID")"
expect_code 404 "delete helper employer profile again returns not found"

parse_resp "$(call_api DELETE "$API_URL/work/users/$WORKER_ID")"
expect_code 200 "delete worker user"

parse_resp "$(call_api DELETE "$API_URL/work/users/$WORKER_ID")"
expect_code 404 "delete worker user again returns not found"

parse_resp "$(call_api DELETE "$API_URL/work/users/$EMPLOYER_ID")"
expect_code 200 "delete helper employer user"

parse_resp "$(call_api DELETE "$API_URL/work/users/$EMPLOYER_ID")"
expect_code 404 "delete helper employer user again returns not found"

echo "SUCCESS: Worker flow passed with consistent entity links and delete coverage."
