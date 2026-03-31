from dotenv import load_dotenv
import os

load_dotenv()


class Settings:
	ENV = os.getenv("ENV", "development")

	MONGO_URL = os.getenv("MONGO_URL", "mongodb://localhost:27017")
	DB_NAME = os.getenv("DB_NAME", "auth_db")

	REDIS_HOST = os.getenv("REDIS_HOST", "localhost")
	REDIS_PORT = int(os.getenv("REDIS_PORT", 6379))

	JWT_SECRET = os.getenv("JWT_SECRET", "super-secret-key")
	JWT_ALGORITHM = os.getenv("JWT_ALGORITHM", "HS256")

	ACCESS_TOKEN_EXPIRE_MINUTES = int(os.getenv("ACCESS_TOKEN_EXPIRE_MINUTES", 15))
	REFRESH_TOKEN_EXPIRE_DAYS = int(os.getenv("REFRESH_TOKEN_EXPIRE_DAYS", 7))

	# Email Configuration (for OTP verification)
	EMAIL_SMTP_SERVER = os.getenv("EMAIL_SMTP_SERVER", "smtp.gmail.com")
	EMAIL_SMTP_PORT = int(os.getenv("EMAIL_SMTP_PORT", 587))
	EMAIL_USERNAME = os.getenv("EMAIL_USERNAME", "")
	EMAIL_SENDER = os.getenv("EMAIL_SENDER", "your-email@gmail.com")
	EMAIL_PASSWORD = os.getenv("EMAIL_PASSWORD", "your-app-password")
	EMAIL_USE_STARTTLS = os.getenv("EMAIL_USE_STARTTLS", "true").lower() in ("1", "true", "yes")


settings = Settings()

MONGO_URL = settings.MONGO_URL
DB_NAME = settings.DB_NAME
REDIS_HOST = settings.REDIS_HOST
REDIS_PORT = settings.REDIS_PORT
JWT_SECRET = settings.JWT_SECRET
JWT_ALGORITHM = settings.JWT_ALGORITHM
ACCESS_TOKEN_EXPIRE_MINUTES = settings.ACCESS_TOKEN_EXPIRE_MINUTES
REFRESH_TOKEN_EXPIRE_DAYS = settings.REFRESH_TOKEN_EXPIRE_DAYS
EMAIL_SMTP_SERVER = settings.EMAIL_SMTP_SERVER
EMAIL_SMTP_PORT = settings.EMAIL_SMTP_PORT
EMAIL_USERNAME = settings.EMAIL_USERNAME
EMAIL_SENDER = settings.EMAIL_SENDER
EMAIL_PASSWORD = settings.EMAIL_PASSWORD
EMAIL_USE_STARTTLS = settings.EMAIL_USE_STARTTLS
ENV = settings.ENV