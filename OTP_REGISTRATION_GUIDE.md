# OTP Registration Flow - Complete Guide

## New Registration Process (2-Step with OTP)

### Step 1: Send OTP to Email
**Endpoint:** `POST /auth/send-otp`

Request:
```bash
curl -X POST http://localhost:8000/auth/send-otp \
  -H "Content-Type: application/json" \
  -d {
    "email": "user@example.com"
  }
```

Response (Success):
```json
{
  "message": "OTP sent to email"
}
```

Success Response (Dev Mode):
- OTP will be printed to console/logs as: `📧 OTP EMAIL TO user@example.com: 123456`
- User receives OTP via email (in production with SMTP configured)

Error Responses:
```json
// Email already registered
{
  "detail": "Email already registered"
}

// Redis/Email service issue
{
  "detail": "Failed to send OTP email, please try again"
}
```

---

### Step 2: Verify OTP and Complete Registration
**Endpoint:** `POST /auth/verify-otp-register`

Request:
```bash
curl -X POST http://localhost:8000/auth/verify-otp-register \
  -H "Content-Type: application/json" \
  -d {
    "email": "user@example.com",
    "otp": "123456",
    "password": "SecurePassword123"
  }
```

Response (Success):
```json
{
  "message": "User registered successfully"
}
```

Error Responses:
```json
// Invalid or expired OTP
{
  "detail": "Invalid or expired OTP"
}

// Email already exists
{
  "detail": "User already exists"
}

// Wrong OTP format
{
  "detail": "Input should be a valid string"
}
```

---

## Login Remains Unchanged
**Endpoint:** `POST /auth/login`

Request:
```bash
curl -X POST http://localhost:8000/auth/login \
  -H "Content-Type: application/json" \
  -d {
    "email": "user@example.com",
    "password": "SecurePassword123"
  }
```

Response:
```json
{
  "access_token": "eyJhbGc...",
  "refresh_token": "eyJhbGc..."
}
```

---

## Technical Details

### OTP Specifications
- **Length:** 6 digits (random)
- **Expiry:** 10 minutes (600 seconds)
- **Storage:** Redis (key: `otp:{email}`)
- **Auto-delete:** OTP is deleted after successful verification

### Email Service
- **Development Mode:** OTP printed to console (see logs)
- **Production Mode:** Requires SMTP configuration
- **Supported Providers:**
  - Gmail (SMTP: smtp.gmail.com:587)
  - Mailtrap (SMTP: live.smtp.mailtrap.io)
  - Sendinblue/Brevo
  - Any standard SMTP server

### Environment Variables (.env)
```env
ENV=development                    # Set to 'production' for email sending
EMAIL_SMTP_SERVER=smtp.gmail.com
EMAIL_SMTP_PORT=587
EMAIL_SENDER=your-email@gmail.com
EMAIL_PASSWORD=your-app-password   # Gmail: App Password, not regular password
```

---

## Setup Instructions

### 1. For Development (Console OTP)
- Set `ENV=development` in .env
- OTP will print to console
- No actual email needed
- Perfect for testing

### 2. For Production (Real Email)
#### Using Gmail:
1. Enable 2-Factor Authentication
2. Generate App Password: https://myaccount.google.com/apppasswords
3. Update .env:
   ```env
   ENV=production
   EMAIL_SENDER=your-email@gmail.com
   EMAIL_PASSWORD=your-app-password
   ```

#### Using Mailtrap (Free):
1. Sign up at https://mailtrap.io
2. Get SMTP credentials from inbox
3. Update .env:
   ```env
   ENV=production
   EMAIL_SMTP_SERVER=live.smtp.mailtrap.io
   EMAIL_SMTP_PORT=2525
   EMAIL_SENDER=your-mailtrap-email
   EMAIL_PASSWORD=your-mailtrap-password
   ```

---

## Files Created/Modified

### New Files
- `app/utils/otp_service.py` - OTP generation and Redis management
- `app/utils/email_service.py` - Email sending service

### Modified Files
- `app/auth/auth_routes.py` - Added /send-otp and /verify-otp-register endpoints
- `app/auth/auth_service.py` - Added send_otp() and updated register_user() for OTP verification
- `app/schemas/user_schema.py` - Added SendOTPRequest and VerifyOTPRequest schemas
- `app/config.py` - Added email configuration variables
- `.env` - Added email configuration

---

## Test Flow (Using test_comprehensive.sh or Postman)

```bash
# 1. Send OTP
curl -X POST http://localhost:8000/auth/send-otp \
  -H "Content-Type: application/json" \
  -d '{"email": "test@example.com"}'

# Check console for OTP (in development mode)

# 2. Verify OTP and Register
curl -X POST http://localhost:8000/auth/verify-otp-register \
  -H "Content-Type: application/json" \
  -d '{
    "email": "test@example.com",
    "otp": "YOUR_OTP_FROM_CONSOLE",
    "password": "TestPassword123"
  }'

# 3. Login with registered account
curl -X POST http://localhost:8000/auth/login \
  -H "Content-Type: application/json" \
  -d '{
    "email": "test@example.com",
    "password": "TestPassword123"
  }'
```

---

## Security Features

1. **OTP Expiration:** OTPs expire after 10 minutes
2. **One-Time Use:** OTP is deleted after successful verification
3. **Rate Limiting Ready:** Can be added to `/send-otp` endpoint if needed
4. **Password Hashing:** Passwords are hashed with bcrypt before storage
5. **Email Validation:** Email format checked by Pydantic models

---

## Notes

- Login flow is **unchanged** - existing tokens still work
- Backward compatibility maintained for all other endpoints
- OTP verification is **required** for new registrations
- Existing users can still login with their credentials
