# Worklink Backend API Guide

## Overview
This API provides:
- Email/password authentication with JWT tokens
- Protected user account endpoints
- Work management endpoints (users, profiles, jobs, bookings, ratings, payments)

Base URL (local):
- `http://localhost:8000`

OpenAPI docs:
- Swagger UI: `http://localhost:8000/docs`
- ReDoc: `http://localhost:8000/redoc`

## Run Locally
```bash
cd "c:\Users\adity\OneDrive\Desktop\Study\Git Repos\worklink-backend"
.\venv\Scripts\Activate.ps1
python -m uvicorn app.main:app --reload
```

## Authentication Model
- Auth endpoints (`/auth/*`) create and validate JWTs.
- User endpoints (`/user/*`) require a valid **access token** in `Authorization: Bearer <token>`.
- Work endpoints (`/work/*`) require a valid **access token** in `Authorization: Bearer <token>`.

Token details:
- Access token type claim: `"type": "access"`
- Refresh token type claim: `"type": "refresh"`
- Default access token expiry: `15` minutes
- Default refresh token expiry: `7` days

## Common Response Notes
- `POST` endpoints currently return `200 OK` (not `201 Created`).
- `DELETE` endpoints currently return `200 OK` with a confirmation body.
- Validation failures from request schema parsing return `422 Unprocessable Entity`.
- Protected endpoints return `401 Unauthorized` for missing/invalid/expired tokens.
- Business/logic failures usually return `400` or `404` depending on endpoint checks.
- Date and datetime fields are returned as ISO strings (for example `"2026-03-31"` or `"2026-03-31T12:15:30"`).

---

## Health Endpoints

### GET /
Returns basic API status and endpoint groups.

Note:
- The `endpoints` array in this response is a high-level route list and is not exhaustive (for example, it does not include `DELETE` route variants).

Sample response (`200`):
```json
{
  "status": "running",
  "message": "API is live",
  "endpoints": {
    "auth": ["/auth/register", "/auth/login"],
    "user": ["/user/profile", "/user/change-password"],
    "work": [
      "/work/users",
      "/work/worker-profile",
      "/work/workers/search",
      "/work/workers/{worker_id}/stats",
      "/work/employer-profile",
      "/work/jobs",
      "/work/bookings",
      "/work/ratings",
      "/work/payments"
    ]
  }
}
```

### GET /health
Simple liveness check.

Sample response (`200`):
```json
{
  "status": "healthy"
}
```

---

## Auth Endpoints

### POST /auth/register
Create an auth user account.

Request body:
```json
{
  "email": "user@example.com",
  "password": "SecurePass123"
}
```

Field rules:
- `email` (string): normalized to lowercase and trimmed before storage.
- `password` (string): hashed before storage.

Success response (`200`):
```json
{
  "message": "user created"
}
```

Possible errors:
- `400`: user already exists or internal registration error.
- `422`: missing/invalid request fields.

Typical error payload:
```json
{
  "detail": "User already exists"
}
```

### POST /auth/login
Authenticate user and return JWT tokens.

Request body:
```json
{
  "email": "user@example.com",
  "password": "SecurePass123"
}
```

Success response (`200`):
```json
{
  "access_token": "<jwt_access_token>",
  "refresh_token": "<jwt_refresh_token>"
}
```

Possible errors:
- `401`: invalid credentials.
- `422`: missing/invalid request fields.

Typical error payload:
```json
{
  "detail": "Invalid credentials"
}
```

---

## User Endpoints (Protected)

All endpoints in this section require:
```http
Authorization: Bearer <access_token>
```

If missing/invalid token, expected error (`401`):
```json
{
  "detail": "Missing or invalid authorization header"
}
```
or
```json
{
  "detail": "Invalid or expired token"
}
```

### GET /user/profile
Get current authenticated user's basic profile.

Success response (`200`):
```json
{
  "id": "67ea7e7e2f71a5a2f94b2f61",
  "email": "user@example.com"
}
```

Possible errors:
- `400`: user not found or lookup error.
- `401`: auth token issues.

### POST /user/change-password
Change password for authenticated user.

Request body:
```json
{
  "old_password": "SecurePass123",
  "new_password": "NewSecurePass456"
}
```

Success response (`200`):
```json
{
  "message": "password changed"
}
```

Possible errors:
- `400`: old password incorrect, user not found, or update error.
- `401`: auth token issues.
- `422`: missing/invalid request fields.

---

## Work Endpoints

Important:
- These endpoints require `Authorization: Bearer <access_token>`.
- IDs such as `id`, `job_id`, `booking_id`, `rating_id`, `payment_id` are generated from Mongo counters.

Common auth errors for all `/work/*` endpoints (`401`):
```json
{
  "detail": "Missing or invalid authorization header"
}
```
or
```json
{
  "detail": "Invalid or expired token"
}
```

### Users

#### POST /work/users
Create a work user.

Request body:
```json
{
  "name": "Aditya",
  "phone": "9999999999",
  "username": "aditya_worker",
  "password": "SecurePass123",
  "role": "Worker"
}
```

Fields:
- `name` (string, required)
- `phone` (string, optional, must be unique if provided)
- `username` (string, optional, must be unique if provided)
- `password` (string, required, stored hashed)
- `role` (string, required, must be `Worker` or `Employer`)

Success response (`200`):
```json
{
  "id": 1,
  "name": "Aditya",
  "phone": "9999999999",
  "username": "aditya_worker",
  "role": "Worker",
  "created_at": "2026-03-31T10:15:20.123456"
}
```

Possible errors:
- `400`: invalid role, duplicate phone, duplicate username, or other create error.
- `422`: missing/invalid fields.

#### GET /work/users
List all work users.

Success response (`200`):
```json
[
  {
    "id": 1,
    "name": "Aditya",
    "phone": "9999999999",
    "username": "aditya_worker",
    "role": "Worker",
    "created_at": "2026-03-31T10:15:20.123456"
  }
]
```

Notes:
- Mongo `_id` and `password` are excluded in this endpoint.

#### DELETE /work/users/{user_id}
Delete a work user by numeric `id`.

Success response (`200`):
```json
{
  "message": "user deleted",
  "id": 1
}
```

Possible errors:
- `404`: user not found.
- `422`: invalid `user_id` path parameter type.

### Worker Profile

#### POST /work/worker-profile
Create worker profile linked to a user with role `Worker`.

Request body:
```json
{
  "worker_id": 1,
  "skills": ["Plumbing", "Electrical"],
  "experience": 5,
  "availability": 1,
  "rating": 0,
  "total_jobs": 0,
  "total_earnings": 0
}
```

Fields:
- `worker_id` (integer, required): ID of the worker user.
- `skills` (array of strings, default: `[]`): List of skills the worker has.
- `experience` (integer, optional): Years of experience.
- `availability` (integer, default: `1`): Availability status.
- `rating` (float, default: `0`): Current rating.
- `total_jobs` (integer, default: `0`): Total jobs completed.
- `total_earnings` (float, default: `0`): Total earnings from completed jobs.

Defaults:
- `availability`: `1`
- `rating`: `0`
- `total_jobs`: `0`
- `skills`: `[]`
- `total_earnings`: `0`

Success response (`200`):
```json
{
  "worker_id": 1,
  "skills": ["Plumbing", "Electrical"],
  "experience": 5,
  "availability": 1,
  "rating": 0,
  "total_jobs": 0,
  "total_earnings": 0
}
```

Possible errors:
- `404`: worker user not found.
- `400`: user role is not `Worker`, profile already exists, or other error.
- `422`: invalid request fields.

#### GET /work/worker-profile
List worker profiles.

Success response (`200`):
```json
[
  {
    "worker_id": 1,
    "skills": ["Plumbing", "Electrical"],
    "experience": 5,
    "availability": 1,
    "rating": 0,
    "total_jobs": 0,
    "total_earnings": 0
  }
]
```

#### GET /work/workers/search
Search workers by skill.

Query parameter:
- `skill` (string, required): The skill to search for.

Success response (`200`):
```json
[
  {
    "user": {
      "id": 1,
      "name": "Aditya",
      "phone": "9999999999",
      "username": "aditya_worker",
      "role": "Worker",
      "created_at": "2026-03-31T10:15:20.123456"
    },
    "profile": {
      "worker_id": 1,
      "skills": ["Plumbing", "Electrical"],
      "experience": 5,
      "availability": 1,
      "rating": 0,
      "total_jobs": 0
    }
  }
]
```

Notes:
- Returns an empty array if no workers have the specified skill.
- Password is excluded from user information.

Possible errors:
- `400`: internal error.
- `422`: missing `skill` query parameter.

#### GET /work/workers/{worker_id}/stats
Get comprehensive statistics for a worker, including aggregated ratings, earnings, and booking history.

Path parameter:
- `worker_id` (integer, required): The worker's user ID.

Success response (`200`):
```json
{
  "worker_id": 1,
  "user": {
    "id": 1,
    "name": "Alice Worker",
    "phone": "9999999999",
    "username": "alice_worker",
    "role": "Worker",
    "created_at": "2026-03-31T10:15:20.123456"
  },
  "profile": {
    "worker_id": 1,
    "skills": ["Plumbing", "Electrical"],
    "experience": 5,
    "availability": 1,
    "rating": 0,
    "total_jobs": 3,
    "total_earnings": 4700
  },
  "stats": {
    "total_ratings_received": 3,
    "average_rating": 4.67,
    "total_bookings": 3,
    "completed_jobs": 3,
    "total_earnings_calculated": 4700,
    "total_earnings_from_profile": 4700
  },
  "recent_ratings": [
    {
      "booking_id": 1,
      "given_by": 2,
      "given_to": 1,
      "rating": 5,
      "review": "Excellent work",
      "rating_id": 1,
      "created_at": "2026-03-31T11:30:00.123456"
    }
  ]
}
```

Notes:
- `stats.total_earnings_calculated`: Sum of all COMPLETED payments for this worker's bookings.
- `stats.total_earnings_from_profile`: Value stored in the worker profile (updated when payments are completed).
- `recent_ratings`: Last 5 ratings given to this worker.
- Password is excluded from user information.

Possible errors:
- `404`: worker not found or worker profile not found.
- `400`: internal error.
- `422`: invalid `worker_id` path parameter type.


#### DELETE /work/worker-profile/{worker_id}
Delete a worker profile by `worker_id`.

Success response (`200`):
```json
{
  "message": "worker_profile deleted",
  "worker_id": 1
}
```

Possible errors:
- `404`: worker profile not found.
- `422`: invalid `worker_id` path parameter type.

### Employer Profile

#### POST /work/employer-profile
Create employer profile linked to a user with role `Employer`.

Request body:
```json
{
  "employer_id": 2,
  "company_name": "ABC Infra",
  "location": "Bengaluru",
  "rating": 0,
  "total_jobs_posted": 0
}
```

Defaults:
- `rating`: `0`
- `total_jobs_posted`: `0`

Success response (`200`):
```json
{
  "employer_id": 2,
  "company_name": "ABC Infra",
  "location": "Bengaluru",
  "rating": 0,
  "total_jobs_posted": 0
}
```

Possible errors:
- `404`: employer user not found.
- `400`: user role is not `Employer`, profile already exists, or other error.
- `422`: invalid request fields.

#### GET /work/employer-profile
List employer profiles.

Success response (`200`):
```json
[
  {
    "employer_id": 2,
    "company_name": "ABC Infra",
    "location": "Bengaluru",
    "rating": 0,
    "total_jobs_posted": 0
  }
]
```

#### DELETE /work/employer-profile/{employer_id}
Delete an employer profile by `employer_id`.

Success response (`200`):
```json
{
  "message": "employer_profile deleted",
  "employer_id": 2
}
```

Possible errors:
- `404`: employer profile not found.
- `422`: invalid `employer_id` path parameter type.

### Jobs

#### POST /work/jobs
Create a job posted by an employer user.

Request body:
```json
{
  "employer_id": 2,
  "title": "Need Electrician",
  "description": "Fix office wiring",
  "location": "Bengaluru",
  "wage": 1200.5,
  "required_skills": "Electrical",
  "job_date": "2026-04-10",
  "status": "OPEN",
  "num_workers": 2
}
```

Fields:
- `employer_id` (integer, required): ID of the employer user.
- `title` (string, required): Job title.
- `description` (string, optional): Job description.
- `location` (string, optional): Job location.
- `wage` (float, optional): Wage amount.
- `required_skills` (string, optional): Required skills description.
- `job_date` (date, optional): Job date in ISO format.
- `status` (string, default: `OPEN`): Job status.
- `num_workers` (integer, default: `1`): Number of workers needed for this job.

Defaults:
- `status`: `OPEN`
- `num_workers`: `1`

Success response (`200`):
```json
{
  "employer_id": 2,
  "title": "Need Electrician",
  "description": "Fix office wiring",
  "location": "Bengaluru",
  "wage": 1200.5,
  "required_skills": "Electrical",
  "job_date": "2026-04-10",
  "status": "OPEN",
  "num_workers": 2,
  "workers_assigned": 0,
  "job_id": 1,
  "created_at": "2026-03-31T10:30:00.123456"
}
```

Notes:
- `workers_assigned`: Tracks how many workers have been assigned to this job (0 initially).
- Once `workers_assigned` reaches `num_workers`, no more workers can book this job.

Possible errors:
- `404`: employer user not found.
- `400`: user role is not `Employer` or other create error.
- `422`: invalid request fields.

#### GET /work/jobs
List jobs.

Success response (`200`):
```json
[
  {
    "employer_id": 2,
    "title": "Need Electrician",
    "description": "Fix office wiring",
    "location": "Bengaluru",
    "wage": 1200.5,
    "required_skills": "Electrical",
    "job_date": "2026-04-10",
    "status": "OPEN",
    "num_workers": 2,
    "workers_assigned": 1,
    "job_id": 1,
    "created_at": "2026-03-31T10:30:00.123456"
  }
]
```

#### DELETE /work/jobs/{job_id}
Delete a job by `job_id`.

Success response (`200`):
```json
{
  "message": "job deleted",
  "job_id": 1
}
```

Possible errors:
- `404`: job not found.
- `422`: invalid `job_id` path parameter type.

### Bookings

#### POST /work/bookings
Create booking for a job by a worker user.

Request body:
```json
{
  "job_id": 1,
  "worker_id": 1,
  "status": "PENDING",
  "check_in_time": null,
  "check_out_time": null
}
```

Defaults:
- `status`: `PENDING`

Success response (`200`):
```json
{
  "job_id": 1,
  "worker_id": 1,
  "status": "PENDING",
  "check_in_time": null,
  "check_out_time": null,
  "booking_id": 1
}
```

Notes:
- A booking increments the job's `workers_assigned` counter.
- A worker cannot book the same job twice.
- If the job's `workers_assigned` already equals `num_workers`, no more workers can book.

Possible errors:
- `404`: job not found or worker user not found.
- `400`: user role is not `Worker`, worker already has a booking for this job, job has no available worker slots, or other create error.
- `422`: invalid request fields.

#### GET /work/bookings
List bookings.

Success response (`200`):
```json
[
  {
    "job_id": 1,
    "worker_id": 1,
    "status": "PENDING",
    "check_in_time": null,
    "check_out_time": null,
    "booking_id": 1
  }
]
```

#### DELETE /work/bookings/{booking_id}
Delete a booking by `booking_id`.

Success response (`200`):
```json
{
  "message": "booking deleted",
  "booking_id": 1
}
```

Notes:
- Deleting a booking decrements the job's `workers_assigned` counter, freeing up a slot.

Possible errors:
- `404`: booking not found.
- `422`: invalid `booking_id` path parameter type.

### Ratings

#### POST /work/ratings
Create rating tied to a booking.

Request body:
```json
{
  "booking_id": 1,
  "given_by": 2,
  "given_to": 1,
  "rating": 5,
  "review": "Great work"
}
```

Validation:
- `rating` must be an integer from `1` to `5`.

Success response (`200`):
```json
{
  "booking_id": 1,
  "given_by": 2,
  "given_to": 1,
  "rating": 5,
  "review": "Great work",
  "rating_id": 1,
  "created_at": "2026-03-31T11:00:00.123456"
}
```

Possible errors:
- `404`: booking not found, `given_by` user not found, or `given_to` user not found.
- `400`: other create error.
- `422`: invalid fields (including out-of-range rating).

#### GET /work/ratings
List ratings.

Success response (`200`):
```json
[
  {
    "booking_id": 1,
    "given_by": 2,
    "given_to": 1,
    "rating": 5,
    "review": "Great work",
    "rating_id": 1,
    "created_at": "2026-03-31T11:00:00.123456"
  }
]
```

#### DELETE /work/ratings/{rating_id}
Delete a rating by `rating_id`.

Success response (`200`):
```json
{
  "message": "rating deleted",
  "rating_id": 1
}
```

Possible errors:
- `404`: rating not found.
- `422`: invalid `rating_id` path parameter type.

### Payments

#### POST /work/payments
Create payment for a booking.

Request body:
```json
{
  "booking_id": 1,
  "amount": 1200.5,
  "payment_status": "PENDING",
  "payment_method": "UPI",
  "payment_date": "2026-03-31T11:20:00"
}
```

Defaults:
- `payment_status`: `PENDING`

Success response (`200`):
```json
{
  "booking_id": 1,
  "amount": 1200.5,
  "payment_status": "PENDING",
  "payment_method": "UPI",
  "payment_date": "2026-03-31T11:20:00",
  "payment_id": 1
}
```

Possible errors:
- `404`: booking not found.
- `400`: other create error.
- `422`: invalid request fields.

Notes:
- If `payment_status` is `COMPLETED`, worker profile values are updated:
  - `total_earnings` is incremented by `amount`.
  - `total_jobs` is incremented by `1`.
- If payment is not `COMPLETED`, worker totals are not updated.

#### GET /work/payments
List payments.

Success response (`200`):
```json
[
  {
    "booking_id": 1,
    "amount": 1200.5,
    "payment_status": "PENDING",
    "payment_method": "UPI",
    "payment_date": "2026-03-31T11:20:00",
    "payment_id": 1
  }
]
```

#### DELETE /work/payments/{payment_id}
Delete a payment by `payment_id`.

Success response (`200`):
```json
{
  "message": "payment deleted",
  "payment_id": 1
}
```

Possible errors:
- `404`: payment not found.
- `422`: invalid `payment_id` path parameter type.

---

## Data/Behavior Notes
- The auth module and `/work/users` use the same Mongo collection (`users`) but with different field patterns.
- `/work/users` uniqueness checks apply only when `phone` or `username` is provided.
- Password hashes may use PBKDF2 (current) or legacy bcrypt verification for older records.
- Redis is configured in the project but not used by these endpoints currently.
- A worker can have multiple bookings across jobs, but only one booking per job.
- Job capacity is controlled by `num_workers`; booking beyond capacity returns `400`.
- Deleting a booking decrements `workers_assigned` for that job.