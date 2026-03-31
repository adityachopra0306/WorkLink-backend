from datetime import datetime
from fastapi import APIRouter, Depends, HTTPException

from app.auth.auth_dependency import get_current_user
from app.database import db
from app.schemas.work_schema import (
    BookingCreateRequest,
    EmployerProfileCreateRequest,
    JobCreateRequest,
    PaymentCreateRequest,
    RatingCreateRequest,
    UserCreateRequest,
    WorkerProfileCreateRequest,
)
from app.utils.id_counter import get_next_sequence
from app.utils.password import hash_password

router = APIRouter(prefix="/work", dependencies=[Depends(get_current_user)])

users = db["users"]
worker_profiles = db["worker_profile"]
employer_profiles = db["employer_profile"]
jobs = db["jobs"]
bookings = db["bookings"]
ratings = db["ratings"]
payments = db["payments"]


def _without_mongo_id(doc: dict) -> dict:
    cleaned = dict(doc)
    cleaned.pop("_id", None)
    return cleaned


@router.post("/users")
async def create_user(data: UserCreateRequest):
    try:
        if data.role not in {"Worker", "Employer"}:
            raise HTTPException(status_code=400, detail="role must be Worker or Employer")

        if data.phone and users.find_one({"phone": data.phone}):
            raise HTTPException(status_code=400, detail="phone already exists")

        if data.username and users.find_one({"username": data.username}):
            raise HTTPException(status_code=400, detail="username already exists")

        user_id = get_next_sequence("users_id")
        now = datetime.utcnow()
        user_doc = {
            "id": user_id,
            "name": data.name,
            "phone": data.phone,
            "username": data.username,
            "password": hash_password(data.password),
            "role": data.role,
            "created_at": now,
        }
        users.insert_one(user_doc)

        return {
            "id": user_id,
            "name": data.name,
            "phone": data.phone,
            "username": data.username,
            "role": data.role,
            "created_at": now,
        }
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


@router.get("/users")
async def list_users():
    items = list(
        users.find({}, {"_id": 0, "password": 0}).sort("id", 1)
    )
    return items


@router.delete("/users/{user_id}")
async def delete_user(user_id: int):
    try:
        result = users.delete_one({"id": user_id})
        if result.deleted_count == 0:
            raise HTTPException(status_code=404, detail="user not found")

        return {"message": "user deleted", "id": user_id}
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


@router.post("/worker-profile")
async def create_worker_profile(data: WorkerProfileCreateRequest):
    try:
        user = users.find_one({"id": data.worker_id}, {"_id": 0, "id": 1, "role": 1})
        if not user:
            raise HTTPException(status_code=404, detail="worker user not found")
        if user.get("role") != "Worker":
            raise HTTPException(status_code=400, detail="user role must be Worker")

        if worker_profiles.find_one({"worker_id": data.worker_id}):
            raise HTTPException(status_code=400, detail="worker_profile already exists")

        doc = data.model_dump()
        worker_profiles.insert_one(doc)
        return _without_mongo_id(doc)
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


@router.get("/worker-profile")
async def list_worker_profiles():
    return list(worker_profiles.find({}, {"_id": 0}).sort("worker_id", 1))


@router.get("/workers/search")
async def search_workers_by_skill(skill: str):
    try:
        # Find all worker profiles with the given skill
        worker_profiles_list = list(
            worker_profiles.find(
                {"skills": skill},
                {"_id": 0}
            )
        )
        
        if not worker_profiles_list:
            return []
        
        # Get worker user details for each profile
        result = []
        for profile in worker_profiles_list:
            user = users.find_one(
                {"id": profile["worker_id"]},
                {"_id": 0, "password": 0}
            )
            if user:
                worker_data = {
                    "user": user,
                    "profile": profile
                }
                result.append(worker_data)
        return result
        
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


@router.get("/workers/{worker_id}/stats")
async def get_worker_stats(worker_id: int):
    try:
        # Get worker profile
        profile = worker_profiles.find_one({"worker_id": worker_id}, {"_id": 0})
        if not profile:
            raise HTTPException(status_code=404, detail="worker not found")
        
        # Get user info
        user = users.find_one({"id": worker_id}, {"_id": 0, "password": 0})
        if not user:
            raise HTTPException(status_code=404, detail="worker user not found")
        
        # Get all ratings given to this worker
        worker_ratings = list(ratings.find({"given_to": worker_id}, {"_id": 0}))
        
        # Calculate average rating
        if worker_ratings:
            avg_rating = sum(r["rating"] for r in worker_ratings) / len(worker_ratings)
        else:
            avg_rating = 0
        
        # Get all bookings for this worker
        worker_bookings = list(bookings.find({"worker_id": worker_id}, {"_id": 0}))
        
        # Get all payments for this worker's bookings
        booking_ids = [b["booking_id"] for b in worker_bookings]
        worker_payments = list(payments.find({"booking_id": {"$in": booking_ids}, "payment_status": "COMPLETED"}, {"_id": 0})) if booking_ids else []
        
        total_earnings = sum(p["amount"] for p in worker_payments)
        
        return {
            "worker_id": worker_id,
            "user": user,
            "profile": profile,
            "stats": {
                "total_ratings_received": len(worker_ratings),
                "average_rating": round(avg_rating, 2) if avg_rating > 0 else 0,
                "total_bookings": len(worker_bookings),
                "completed_jobs": profile.get("total_jobs", 0),
                "total_earnings_calculated": total_earnings,
                "total_earnings_from_profile": profile.get("total_earnings", 0)
            },
            "recent_ratings": worker_ratings[-5:] if len(worker_ratings) > 5 else worker_ratings
        }
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


@router.delete("/worker-profile/{worker_id}")
async def delete_worker_profile(worker_id: int):
    try:
        result = worker_profiles.delete_one({"worker_id": worker_id})
        if result.deleted_count == 0:
            raise HTTPException(status_code=404, detail="worker_profile not found")

        return {"message": "worker_profile deleted", "worker_id": worker_id}
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


@router.post("/employer-profile")
async def create_employer_profile(data: EmployerProfileCreateRequest):
    try:
        user = users.find_one({"id": data.employer_id}, {"_id": 0, "id": 1, "role": 1})
        if not user:
            raise HTTPException(status_code=404, detail="employer user not found")
        if user.get("role") != "Employer":
            raise HTTPException(status_code=400, detail="user role must be Employer")

        if employer_profiles.find_one({"employer_id": data.employer_id}):
            raise HTTPException(status_code=400, detail="employer_profile already exists")

        doc = data.model_dump()
        employer_profiles.insert_one(doc)
        return _without_mongo_id(doc)
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


@router.get("/employer-profile")
async def list_employer_profiles():
    return list(employer_profiles.find({}, {"_id": 0}).sort("employer_id", 1))


@router.delete("/employer-profile/{employer_id}")
async def delete_employer_profile(employer_id: int):
    try:
        result = employer_profiles.delete_one({"employer_id": employer_id})
        if result.deleted_count == 0:
            raise HTTPException(status_code=404, detail="employer_profile not found")

        return {"message": "employer_profile deleted", "employer_id": employer_id}
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


@router.post("/jobs")
async def create_job(data: JobCreateRequest):
    try:
        employer = users.find_one({"id": data.employer_id}, {"_id": 0, "id": 1, "role": 1})
        if not employer:
            raise HTTPException(status_code=404, detail="employer user not found")
        if employer.get("role") != "Employer":
            raise HTTPException(status_code=400, detail="user role must be Employer")

        job_id = get_next_sequence("jobs_id")
        now = datetime.utcnow()
        doc = data.model_dump()
        if doc.get("job_date") is not None:
            doc["job_date"] = doc["job_date"].isoformat()
        doc["job_id"] = job_id
        doc["created_at"] = now
        doc["num_workers"] = max(1, doc.get("num_workers", 1))  # Ensure at least 1 worker
        doc["workers_assigned"] = 0  # Track how many workers are assigned

        jobs.insert_one(doc)
        return _without_mongo_id(doc)
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


@router.get("/jobs")
async def list_jobs():
    return list(jobs.find({}, {"_id": 0}).sort("job_id", 1))


@router.delete("/jobs/{job_id}")
async def delete_job(job_id: int):
    try:
        result = jobs.delete_one({"job_id": job_id})
        if result.deleted_count == 0:
            raise HTTPException(status_code=404, detail="job not found")

        return {"message": "job deleted", "job_id": job_id}
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


@router.post("/bookings")
async def create_booking(data: BookingCreateRequest):
    try:
        job = jobs.find_one({"job_id": data.job_id}, {"_id": 0, "job_id": 1, "num_workers": 1, "workers_assigned": 1})
        if not job:
            raise HTTPException(status_code=404, detail="job not found")
        
        # Check if job has available slots
        workers_assigned = job.get("workers_assigned", 0)
        num_workers = job.get("num_workers", 1)
        if workers_assigned >= num_workers:
            raise HTTPException(status_code=400, detail="job has no available worker slots")
        
        # Check if worker already booked this job
        existing_booking = bookings.find_one({"job_id": data.job_id, "worker_id": data.worker_id})
        if existing_booking:
            raise HTTPException(status_code=400, detail="worker already has a booking for this job")

        worker = users.find_one({"id": data.worker_id}, {"_id": 0, "id": 1, "role": 1})
        if not worker:
            raise HTTPException(status_code=404, detail="worker user not found")
        if worker.get("role") != "Worker":
            raise HTTPException(status_code=400, detail="user role must be Worker")

        booking_id = get_next_sequence("bookings_id")
        doc = data.model_dump()
        doc["booking_id"] = booking_id
        bookings.insert_one(doc)
        
        # Increment workers_assigned in the job
        jobs.update_one({"job_id": data.job_id}, {"$inc": {"workers_assigned": 1}})
        
        return _without_mongo_id(doc)
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


@router.get("/bookings")
async def list_bookings():
    return list(bookings.find({}, {"_id": 0}).sort("booking_id", 1))


@router.delete("/bookings/{booking_id}")
async def delete_booking(booking_id: int):
    try:
        booking = bookings.find_one({"booking_id": booking_id}, {"_id": 0, "job_id": 1})
        if not booking:
            raise HTTPException(status_code=404, detail="booking not found")
        
        # Decrement workers_assigned in the job
        job_id = booking.get("job_id")
        if job_id:
            jobs.update_one({"job_id": job_id}, {"$inc": {"workers_assigned": -1}})
        
        result = bookings.delete_one({"booking_id": booking_id})

        return {"message": "booking deleted", "booking_id": booking_id}
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


@router.post("/ratings")
async def create_rating(data: RatingCreateRequest):
    try:
        booking = bookings.find_one({"booking_id": data.booking_id}, {"_id": 0, "booking_id": 1})
        if not booking:
            raise HTTPException(status_code=404, detail="booking not found")

        if not users.find_one({"id": data.given_by}, {"_id": 0, "id": 1}):
            raise HTTPException(status_code=404, detail="given_by user not found")
        if not users.find_one({"id": data.given_to}, {"_id": 0, "id": 1}):
            raise HTTPException(status_code=404, detail="given_to user not found")

        rating_id = get_next_sequence("ratings_id")
        now = datetime.utcnow()
        doc = data.model_dump()
        doc["rating_id"] = rating_id
        doc["created_at"] = now

        ratings.insert_one(doc)
        return _without_mongo_id(doc)
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


@router.get("/ratings")
async def list_ratings():
    return list(ratings.find({}, {"_id": 0}).sort("rating_id", 1))


@router.delete("/ratings/{rating_id}")
async def delete_rating(rating_id: int):
    try:
        result = ratings.delete_one({"rating_id": rating_id})
        if result.deleted_count == 0:
            raise HTTPException(status_code=404, detail="rating not found")

        return {"message": "rating deleted", "rating_id": rating_id}
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


@router.post("/payments")
async def create_payment(data: PaymentCreateRequest):
    try:
        booking = bookings.find_one({"booking_id": data.booking_id}, {"_id": 0, "booking_id": 1, "worker_id": 1, "job_id": 1})
        if not booking:
            raise HTTPException(status_code=404, detail="booking not found")

        payment_id = get_next_sequence("payments_id")
        doc = data.model_dump()
        doc["payment_id"] = payment_id
        payments.insert_one(doc)
        
        # If payment is COMPLETED, update worker profile
        if data.payment_status == "COMPLETED" and booking.get("worker_id"):
            worker_id = booking["worker_id"]
            # Increment total_earnings and total_jobs
            worker_profiles.update_one(
                {"worker_id": worker_id},
                {"$inc": {"total_earnings": data.amount, "total_jobs": 1}}
            )
        
        return _without_mongo_id(doc)
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


@router.get("/payments")
async def list_payments():
    return list(payments.find({}, {"_id": 0}).sort("payment_id", 1))


@router.delete("/payments/{payment_id}")
async def delete_payment(payment_id: int):
    try:
        result = payments.delete_one({"payment_id": payment_id})
        if result.deleted_count == 0:
            raise HTTPException(status_code=404, detail="payment not found")

        return {"message": "payment deleted", "payment_id": payment_id}
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))

