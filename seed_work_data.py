from __future__ import annotations

import argparse
import random
from datetime import UTC, datetime
from typing import Any

from pymongo.errors import OperationFailure

from app.database import db
from app.utils.password import hash_password

users = db["users"]
worker_profiles = db["worker_profile"]
employer_profiles = db["employer_profile"]
counters = db["counters"]

SKILLS_POOL = [
    "carpentry",
    "plumbing",
    "cleaning",
    "cooking",
    "electrical",
    "painting",
    "welding",
    "masonry",
    "gardening",
    "delivery",
    "driving",
    "security",
    "housekeeping",
    "tailoring",
    "mechanic",
]

CITIES = [
    "Delhi",
    "Mumbai",
    "Bengaluru",
    "Pune",
    "Hyderabad",
    "Chennai",
    "Kolkata",
    "Jaipur",
    "Lucknow",
    "Ahmedabad",
]

FIRST_NAMES = [
    "Aarav",
    "Vivaan",
    "Aditya",
    "Ishaan",
    "Kabir",
    "Anaya",
    "Diya",
    "Meera",
    "Riya",
    "Kavya",
    "Arjun",
    "Rahul",
    "Neha",
    "Sneha",
    "Rohit",
]

LAST_NAMES = [
    "Sharma",
    "Verma",
    "Patel",
    "Singh",
    "Gupta",
    "Khan",
    "Iyer",
    "Reddy",
    "Mehta",
    "Nair",
]

COMPANY_PREFIX = [
    "Prime",
    "Urban",
    "BlueSky",
    "QuickFix",
    "Trusted",
    "NorthStar",
    "SkillHub",
    "SmartServe",
]

COMPANY_SUFFIX = [
    "Services",
    "Works",
    "Solutions",
    "Labor Co",
    "Enterprises",
]


def _safe_create_indexes() -> None:
    """Create unique indexes used by work routes. Skip if duplicates already exist."""
    index_specs = [
        (users, [("id", 1)], {"unique": True, "partialFilterExpression": {"id": {"$exists": True}}}),
        (users, [("phone", 1)], {"unique": True, "partialFilterExpression": {"phone": {"$type": "string"}}}),
        (users, [("username", 1)], {"unique": True, "partialFilterExpression": {"username": {"$type": "string"}}}),
        (worker_profiles, [("worker_id", 1)], {"unique": True}),
        (employer_profiles, [("employer_id", 1)], {"unique": True}),
    ]

    for collection, keys, kwargs in index_specs:
        try:
            collection.create_index(keys, **kwargs)
        except OperationFailure as exc:
            print(f"[warn] Could not create index on {collection.name}: {exc.details if hasattr(exc, 'details') else exc}")


def _get_next_start_id() -> int:
    max_doc = users.find({"id": {"$exists": True}}, {"id": 1, "_id": 0}).sort("id", -1).limit(1)
    max_id = 0
    for doc in max_doc:
        max_id = int(doc["id"])
    return max_id + 1


def _random_name() -> str:
    return f"{random.choice(FIRST_NAMES)} {random.choice(LAST_NAMES)}"


def _random_company() -> str:
    return f"{random.choice(COMPANY_PREFIX)} {random.choice(COMPANY_SUFFIX)}"


def _build_worker_profile(user_id: int) -> dict[str, Any]:
    skills_count = random.randint(2, 4)
    skills = random.sample(SKILLS_POOL, skills_count)
    total_jobs = random.randint(0, 120)
    return {
        "worker_id": user_id,
        "skills": skills,
        "experience": random.randint(0, 12),
        "availability": random.randint(0, 1),
        "rating": round(random.uniform(3.2, 5.0), 1),
        "total_jobs": total_jobs,
        "total_earnings": float(total_jobs * random.randint(350, 1200)),
    }


def _build_employer_profile(user_id: int) -> dict[str, Any]:
    return {
        "employer_id": user_id,
        "company_name": _random_company(),
        "location": random.choice(CITIES),
        "rating": round(random.uniform(3.0, 5.0), 1),
        "total_jobs_posted": random.randint(0, 180),
    }


def seed_work_data(total: int, worker_count: int, employer_count: int, password: str) -> None:
    if worker_count + employer_count != total:
        raise ValueError("worker_count + employer_count must equal total")

    _safe_create_indexes()

    start_id = _get_next_start_id()
    now = datetime.now(UTC)

    users_to_insert: list[dict[str, Any]] = []
    worker_profiles_to_insert: list[dict[str, Any]] = []
    employer_profiles_to_insert: list[dict[str, Any]] = []

    hashed_password = hash_password(password)

    current_id = start_id
    base_tag = datetime.now(UTC).strftime("%Y%m%d%H%M%S")

    for i in range(worker_count):
        user_id = current_id
        current_id += 1

        user_doc = {
            "id": user_id,
            "name": _random_name(),
            "phone": f"900{base_tag[-4:]}{user_id:04d}",
            "username": f"worker_{base_tag}_{user_id}",
            "password": hashed_password,
            "role": "Worker",
            "created_at": now,
        }
        users_to_insert.append(user_doc)
        worker_profiles_to_insert.append(_build_worker_profile(user_id))

    for i in range(employer_count):
        user_id = current_id
        current_id += 1

        user_doc = {
            "id": user_id,
            "name": _random_name(),
            "phone": f"901{base_tag[-4:]}{user_id:04d}",
            "username": f"employer_{base_tag}_{user_id}",
            "password": hashed_password,
            "role": "Employer",
            "created_at": now,
        }
        users_to_insert.append(user_doc)
        employer_profiles_to_insert.append(_build_employer_profile(user_id))

    if users_to_insert:
        users.insert_many(users_to_insert, ordered=True)
    if worker_profiles_to_insert:
        worker_profiles.insert_many(worker_profiles_to_insert, ordered=True)
    if employer_profiles_to_insert:
        employer_profiles.insert_many(employer_profiles_to_insert, ordered=True)

    counters.update_one(
        {"_id": "users_id"},
        {"$set": {"seq": current_id - 1}},
        upsert=True,
    )

    print("Seed completed successfully")
    print(f"Inserted users: {len(users_to_insert)}")
    print(f"Inserted worker profiles: {len(worker_profiles_to_insert)}")
    print(f"Inserted employer profiles: {len(employer_profiles_to_insert)}")
    print(f"User IDs range: {start_id} - {current_id - 1}")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Seed users, worker profiles, and employer profiles directly in MongoDB.")
    parser.add_argument("--total", type=int, default=50, help="Total users to create")
    parser.add_argument("--workers", type=int, default=30, help="Number of Worker users")
    parser.add_argument("--employers", type=int, default=20, help="Number of Employer users")
    parser.add_argument("--password", type=str, default="SeedPass123!", help="Password for all seeded users")
    return parser.parse_args()


if __name__ == "__main__":
    args = parse_args()
    seed_work_data(total=args.total, worker_count=args.workers, employer_count=args.employers, password=args.password)
