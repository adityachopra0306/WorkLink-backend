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

AUTH_EMAIL="worktest_employer_${TS}@example.com"
AUTH_PASSWORD="TestPass123"

EMPLOYER_USERNAME="employer_${TS}"
EMPLOYER_PHONE="91${TS: -8}"
WORKER_USERNAME="worker_for_employer_${TS}"
WORKER_PHONE="81${TS: -8}"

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

echo "== Employer endpoint test =="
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
expect_code 200 "create employer user"
EMPLOYER_ID=$(echo "$BODY" | jq -r '.id')

parse_resp "$(call_api GET "$API_URL/work/users")"
expect_code 200 "list users"
echo "$BODY" | jq -e --argjson id "$EMPLOYER_ID" '.[] | select(.id==$id and .role=="Employer")' >/dev/null || {
  echo "FAILED: employer user role/id consistency check"
  exit 1
}
echo "PASS: employer role/id consistency"

EMP_PROFILE_PAYLOAD=$(jq -nc --argjson employer_id "$EMPLOYER_ID" '{employer_id:$employer_id, company_name:"Acme Co", location:"Delhi", rating:0, total_jobs_posted:0}')
parse_resp "$(call_api POST "$API_URL/work/employer-profile" "$EMP_PROFILE_PAYLOAD")"
expect_code 200 "create employer profile"

parse_resp "$(call_api GET "$API_URL/work/employer-profile")"
expect_code 200 "list employer profile"
echo "$BODY" | jq -e --argjson id "$EMPLOYER_ID" '.[] | select(.employer_id==$id)' >/dev/null || {
  echo "FAILED: employer_profile not found for employer_id=$EMPLOYER_ID"
  exit 1
}
echo "PASS: employer_profile linked"

WORKER_PAYLOAD=$(jq -nc \
  --arg name "Worker $TS" \
  --arg phone "$WORKER_PHONE" \
  --arg username "$WORKER_USERNAME" \
  '{name:$name, phone:$phone, username:$username, password:"Pass123", role:"Worker"}')
parse_resp "$(call_api POST "$API_URL/work/users" "$WORKER_PAYLOAD")"
expect_code 200 "create helper worker"
WORKER_ID=$(echo "$BODY" | jq -r '.id')

WORKER_PROFILE_PAYLOAD=$(jq -nc --argjson worker_id "$WORKER_ID" '{worker_id:$worker_id, skills:["Plumbing"], experience:2, availability:1, rating:0, total_jobs:0}')
parse_resp "$(call_api POST "$API_URL/work/worker-profile" "$WORKER_PROFILE_PAYLOAD")"
expect_code 200 "create helper worker profile"

JOB_PAYLOAD=$(jq -nc --argjson employer_id "$EMPLOYER_ID" '{employer_id:$employer_id, title:"Pipe fix", description:"Kitchen leakage", location:"Delhi", wage:1000, required_skills:"Plumbing", job_date:"2026-03-30", status:"OPEN", num_workers:2}')
parse_resp "$(call_api POST "$API_URL/work/jobs" "$JOB_PAYLOAD")"
expect_code 200 "create job with 2 worker slots"
JOB_ID=$(echo "$BODY" | jq -r '.job_id')

parse_resp "$(call_api GET "$API_URL/work/jobs")"
expect_code 200 "list jobs"
echo "$BODY" | jq -e --argjson job_id "$JOB_ID" --argjson employer_id "$EMPLOYER_ID" '.[] | select(.job_id==$job_id and .employer_id==$employer_id and .num_workers==2)' >/dev/null || {
  echo "FAILED: job does not map to employer or missing num_workers"
  exit 1
}
echo "PASS: job linked to employer with num_workers"

BOOKING_PAYLOAD=$(jq -nc --argjson job_id "$JOB_ID" --argjson worker_id "$WORKER_ID" '{job_id:$job_id, worker_id:$worker_id, status:"PENDING"}')
parse_resp "$(call_api POST "$API_URL/work/bookings" "$BOOKING_PAYLOAD")"
expect_code 200 "create first booking"
BOOKING_ID=$(echo "$BODY" | jq -r '.booking_id')

# Create second worker for testing multiple workers on same job
WORKER2_PHONE="82${TS: -8}"
WORKER2_PAYLOAD=$(jq -nc \
  --arg name "Worker2 $TS" \
  --arg phone "$WORKER2_PHONE" \
  --arg username "worker2_${TS}" \
  '{name:$name, phone:$phone, username:$username, password:"Pass123", role:"Worker"}')
parse_resp "$(call_api POST "$API_URL/work/users" "$WORKER2_PAYLOAD")"
expect_code 200 "create second worker user"
WORKER2_ID=$(echo "$BODY" | jq -r '.id')

WORKER2_PROFILE_PAYLOAD=$(jq -nc --argjson worker_id "$WORKER2_ID" '{worker_id:$worker_id, skills:["Plumbing"], experience:3, availability:1, rating:0, total_jobs:0}')
parse_resp "$(call_api POST "$API_URL/work/worker-profile" "$WORKER2_PROFILE_PAYLOAD")"
expect_code 200 "create second worker profile"

BOOKING2_PAYLOAD=$(jq -nc --argjson job_id "$JOB_ID" --argjson worker_id "$WORKER2_ID" '{job_id:$job_id, worker_id:$worker_id, status:"PENDING"}')
parse_resp "$(call_api POST "$API_URL/work/bookings" "$BOOKING2_PAYLOAD")"
expect_code 200 "create second booking for same job"
BOOKING2_ID=$(echo "$BODY" | jq -r '.booking_id')

RATING_PAYLOAD=$(jq -nc --argjson booking_id "$BOOKING_ID" --argjson given_by "$EMPLOYER_ID" --argjson given_to "$WORKER_ID" '{booking_id:$booking_id, given_by:$given_by, given_to:$given_to, rating:5, review:"Good work"}')
parse_resp "$(call_api POST "$API_URL/work/ratings" "$RATING_PAYLOAD")"
expect_code 200 "create rating"

PAYMENT_PAYLOAD=$(jq -nc --argjson booking_id "$BOOKING_ID" '{booking_id:$booking_id, amount:1000, payment_status:"PENDING", payment_method:"cash"}')
parse_resp "$(call_api POST "$API_URL/work/payments" "$PAYMENT_PAYLOAD")"
expect_code 200 "create payment"
PAYMENT_ID=$(echo "$BODY" | jq -r '.payment_id')

parse_resp "$(call_api DELETE "$API_URL/work/payments/$PAYMENT_ID")"
expect_code 200 "delete payment"

parse_resp "$(call_api DELETE "$API_URL/work/payments/$PAYMENT_ID")"
expect_code 404 "delete payment again returns not found"

parse_resp "$(call_api GET "$API_URL/work/ratings")"
expect_code 200 "list ratings"
RATING_ID=$(echo "$BODY" | jq -r --argjson booking_id "$BOOKING_ID" --argjson given_by "$EMPLOYER_ID" --argjson given_to "$WORKER_ID" '.[] | select(.booking_id==$booking_id and .given_by==$given_by and .given_to==$given_to) | .rating_id' | head -n1)
if [ -z "$RATING_ID" ] || [ "$RATING_ID" = "null" ]; then
  echo "FAILED: rating not found for delete"
  exit 1
fi

parse_resp "$(call_api DELETE "$API_URL/work/ratings/$RATING_ID")"
expect_code 200 "delete rating"

parse_resp "$(call_api DELETE "$API_URL/work/ratings/$RATING_ID")"
expect_code 404 "delete rating again returns not found"

parse_resp "$(call_api DELETE "$API_URL/work/bookings/$BOOKING_ID")"
expect_code 200 "delete booking"

parse_resp "$(call_api DELETE "$API_URL/work/bookings/$BOOKING_ID")"
expect_code 404 "delete booking again returns not found"

parse_resp "$(call_api DELETE "$API_URL/work/jobs/$JOB_ID")"
expect_code 200 "delete job"

parse_resp "$(call_api DELETE "$API_URL/work/jobs/$JOB_ID")"
expect_code 404 "delete job again returns not found"

parse_resp "$(call_api DELETE "$API_URL/work/worker-profile/$WORKER_ID")"
expect_code 200 "delete helper worker profile"

parse_resp "$(call_api DELETE "$API_URL/work/worker-profile/$WORKER_ID")"
expect_code 404 "delete helper worker profile again returns not found"

parse_resp "$(call_api DELETE "$API_URL/work/worker-profile/$WORKER2_ID")"
expect_code 200 "delete second worker profile"

parse_resp "$(call_api DELETE "$API_URL/work/users/$WORKER2_ID")"
expect_code 200 "delete second worker user"

parse_resp "$(call_api DELETE "$API_URL/work/employer-profile/$EMPLOYER_ID")"
expect_code 200 "delete employer profile"

parse_resp "$(call_api DELETE "$API_URL/work/employer-profile/$EMPLOYER_ID")"
expect_code 404 "delete employer profile again returns not found"

parse_resp "$(call_api DELETE "$API_URL/work/users/$WORKER_ID")"
expect_code 200 "delete helper worker user"

parse_resp "$(call_api DELETE "$API_URL/work/users/$WORKER_ID")"
expect_code 404 "delete helper worker user again returns not found"

parse_resp "$(call_api DELETE "$API_URL/work/users/$EMPLOYER_ID")"
expect_code 200 "delete employer user"

parse_resp "$(call_api DELETE "$API_URL/work/users/$EMPLOYER_ID")"
expect_code 404 "delete employer user again returns not found"

echo "SUCCESS: Employer flow passed with consistent entity links and delete coverage."
