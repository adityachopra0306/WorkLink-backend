from fastapi import APIRouter, HTTPException
from app.schemas.user_schema import RegisterRequest, LoginRequest, SendOTPRequest, VerifyOTPRequest
from app.auth.auth_service import register_user, login_user, send_otp

router = APIRouter(prefix="/auth")


@router.post("/send-otp")
def send_otp_endpoint(data: SendOTPRequest):
    """Send OTP to email for registration."""
    try:
        send_otp(data.email)
        return {"message": "OTP sent to email"}
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


@router.post("/verify-otp-register")
def verify_otp_and_register(data: VerifyOTPRequest):
    """Verify OTP and register user."""
    try:
        register_user(data.email, data.password, data.otp)
        return {"message": "User registered successfully"}
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


@router.post("/login")
def login(data: LoginRequest):
    try:
        tokens = login_user(data.email, data.password)
        return tokens
    except Exception as e:
        raise HTTPException(status_code=401, detail=str(e))