import random
import string
from app.database import redis_client


OTP_EXPIRY_SECONDS = 600  # 10 minutes


def generate_otp() -> str:
    """Generate a random 6-digit OTP."""
    return ''.join(random.choices(string.digits, k=6))


def store_otp(email: str, otp: str) -> bool:
    """Store OTP in Redis with expiration."""
    try:
        key = f"otp:{email.lower().strip()}"
        redis_client.setex(key, OTP_EXPIRY_SECONDS, otp)
        return True
    except Exception as e:
        print(f"❌ Failed to store OTP: {str(e)}")
        return False


def verify_otp(email: str, otp: str) -> bool:
    """Verify if the provided OTP matches the stored one."""
    try:
        key = f"otp:{email.lower().strip()}"
        stored_otp = redis_client.get(key)
        
        if not stored_otp:
            return False
        
        # Verify OTP matches
        if stored_otp == otp:
            # Delete OTP after successful verification
            redis_client.delete(key)
            return True
        
        return False
    except Exception as e:
        print(f"❌ Failed to verify OTP: {str(e)}")
        return False


def get_otp_remaining_time(email: str) -> int:
    """Get remaining time for OTP in seconds."""
    try:
        key = f"otp:{email.lower().strip()}"
        ttl = redis_client.ttl(key)
        return ttl if ttl > 0 else 0
    except Exception:
        return 0


def delete_otp(email: str) -> bool:
    """Delete OTP from Redis."""
    try:
        key = f"otp:{email.lower().strip()}"
        redis_client.delete(key)
        return True
    except Exception:
        return False
