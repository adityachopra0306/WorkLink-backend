from app.database import db
from app.utils.password import hash_password, verify_password
from app.auth.jwt_handler import create_access_token, create_refresh_token
from app.utils.otp_service import generate_otp, store_otp, verify_otp as verify_otp_code
from app.utils.email_service import send_otp_email
from bson.objectid import ObjectId

users = db["users"]


def send_otp(email: str) -> bool:
    """Generate and send OTP to email."""
    email = email.lower().strip()
    
    # Check if user already exists
    existing = users.find_one({"email": email})
    if existing:
        raise Exception("Email already registered")
    
    # Generate OTP
    otp = generate_otp()
    
    # Store in Redis
    if not store_otp(email, otp):
        raise Exception("Failed to generate OTP, please try again")
    
    # Send email
    if not send_otp_email(email, otp):
        raise Exception("Failed to send OTP email, please try again")
    
    return True


def register_user(email: str, password: str, otp: str) -> bool:
    """Register user after OTP verification."""
    email = email.lower().strip()
    
    # Verify OTP
    if not verify_otp_code(email, otp):
        raise Exception("Invalid or expired OTP")
    
    # Check if user already exists (double-check)
    existing = users.find_one({"email": email})
    if existing:
        raise Exception("User already exists")
    
    # Hash password and register
    hashed = hash_password(password)
    users.insert_one({
        "email": email,
        "password": hashed
    })
    
    return True


def login_user(email: str, password: str):
    email = email.lower().strip()
    
    user = users.find_one({"email": email})
    if not user:
        raise Exception("Invalid credentials")

    if not verify_password(password, user["password"]):
        raise Exception("Invalid credentials")

    access = create_access_token(str(user["_id"]))
    refresh = create_refresh_token(str(user["_id"]))

    return {"access_token": access, "refresh_token": refresh}


def get_user_by_id(user_id: str):
    try:
        user = users.find_one({"_id": ObjectId(user_id)})
        if not user:
            raise Exception("User not found")
        return {"id": str(user["_id"]), "email": user["email"]}
    except Exception as e:
        raise Exception(str(e))


def change_password(user_id: str, old_password: str, new_password: str):
    try:
        user = users.find_one({"_id": ObjectId(user_id)})
        if not user:
            raise Exception("User not found")
        
        if not verify_password(old_password, user["password"]):
            raise Exception("Old password incorrect")
        
        hashed = hash_password(new_password)
        users.update_one({"_id": ObjectId(user_id)}, {"$set": {"password": hashed}})
        return True
    
    except Exception as e:
        raise Exception(str(e))