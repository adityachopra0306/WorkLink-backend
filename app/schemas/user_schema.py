from pydantic import BaseModel
from typing import Optional


class RegisterRequest(BaseModel):
    email: str
    password: str


class LoginRequest(BaseModel):
    email: str
    password: str


class SendOTPRequest(BaseModel):
    email: str


class VerifyOTPRequest(BaseModel):
    email: str
    otp: str
    password: str


class UserProfileResponse(BaseModel):
    id: str
    email: str


class ChangePasswordRequest(BaseModel):
    old_password: str
    new_password: str