from datetime import date, datetime
from pydantic import BaseModel, Field


class UserCreateRequest(BaseModel):
    name: str
    phone: str | None = None
    username: str | None = None
    password: str
    role: str


class WorkerProfileCreateRequest(BaseModel):
    worker_id: int
    skills: list[str] = []
    experience: int | None = None
    availability: int = 1
    rating: float = 0
    total_jobs: int = 0
    total_earnings: float = 0


class EmployerProfileCreateRequest(BaseModel):
    employer_id: int
    company_name: str | None = None
    location: str | None = None
    rating: float = 0
    total_jobs_posted: int = 0


class JobCreateRequest(BaseModel):
    employer_id: int
    title: str
    description: str | None = None
    location: str | None = None
    wage: float | None = None
    required_skills: str | None = None
    job_date: date | None = None
    status: str = "OPEN"
    num_workers: int = 1


class BookingCreateRequest(BaseModel):
    job_id: int
    worker_id: int
    status: str = "PENDING"
    check_in_time: datetime | None = None
    check_out_time: datetime | None = None


class RatingCreateRequest(BaseModel):
    booking_id: int
    given_by: int
    given_to: int
    rating: int = Field(ge=1, le=5)
    review: str | None = None


class PaymentCreateRequest(BaseModel):
    booking_id: int
    amount: float
    payment_status: str = "PENDING"
    payment_method: str | None = None
    payment_date: datetime | None = None
