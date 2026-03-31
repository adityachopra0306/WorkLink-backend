# OTP Registration API - Postman Quick Reference

## Import into Postman

Use these snippets in Postman or any HTTP client.

---

## 1. Send OTP to Email

**Method:** `POST`  
**URL:** `http://localhost:8000/auth/send-otp`

### Headers
```
Content-Type: application/json
```

### Body (JSON)
```json
{
  "email": "user@example.com"
}
```

### Success Response (200)
```json
{
  "message": "OTP sent to email"
}
```

### Note for Development
- Check your console/application logs
- You will see: `📧 OTP EMAIL TO user@example.com: 123456`
- Save this OTP for the next step

---

## 2. Verify OTP & Register User

**Method:** `POST`  
**URL:** `http://localhost:8000/auth/verify-otp-register`

### Headers
```
Content-Type: application/json
```

### Body (JSON)
```json
{
  "email": "user@example.com",
  "otp": "123456",
  "password": "SecurePassword123"
}
```

### Example with variables (if using Postman environment)
```json
{
  "email": "{{test_email}}",
  "otp": "{{otp_code}}",
  "password": "{{password}}"
}
```

### Success Response (200)
```json
{
  "message": "User registered successfully"
}
```

---

## 3. Login (Unchanged)

**Method:** `POST`  
**URL:** `http://localhost:8000/auth/login`

### Headers
```
Content-Type: application/json
```

### Body (JSON)
```json
{
  "email": "user@example.com",
  "password": "SecurePassword123"
}
```

### Success Response (200)
```json
{
  "access_token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...",
  "refresh_token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9..."
}
```

---

## Test Workflow in Postman

### Setup Environment Variables (Optional)
```json
{
  "api_url": "http://localhost:8000",
  "test_email": "test_{{$timestamp}}@example.com",
  "test_password": "TestPass123!",
  "otp_code": ""
}
```

### Step 1: Send OTP
1. Create request with URL: `{{api_url}}/auth/send-otp`
2. Set body: `{"email": "{{test_email}}"}`
3. Send request
4. Check console logs for OTP
5. Manually copy OTP and paste into `otp_code` environment variable

### Step 2: Verify OTP & Register
1. Create request with URL: `{{api_url}}/auth/verify-otp-register`
2. Set body:
```json
{
  "email": "{{test_email}}",
  "otp": "{{otp_code}}",
  "password": "{{test_password}}"
}
```
3. Send request
4. Should see success message

### Step 3: Login
1. Create request with URL: `{{api_url}}/auth/login`
2. Set body:
```json
{
  "email": "{{test_email}}",
  "password": "{{test_password}}"
}
```
3. Send request
4. Should receive access_token and refresh_token

---

## Error Scenarios & Solutions

### ❌ "Email already registered"
**Reason:** This email was already used for registration  
**Solution:** Use a different email address

### ❌ "Invalid or expired OTP"
**Reason:** OTP was incorrect or expired (10 minutes timeout)  
**Solution:** Request a new OTP by calling `/auth/send-otp` again

### ❌ "Failed to send OTP email"
**Reason:** Redis/email service issue  
**Solution:** 
- Check if Redis is running
- For production, verify SMTP credentials in .env
- Check application logs for details

### ❌ "Invalid credentials" (on login)
**Reason:** Wrong password or email doesn't exist  
**Solution:** 
- Verify email matches what was registered
- Check password is correct
- Try registering a new account if forgotten

---

## cURL Examples

### Send OTP
```bash
curl -X POST http://localhost:8000/auth/send-otp \
  -H "Content-Type: application/json" \
  -d '{"email":"test@example.com"}'
```

### Verify OTP & Register
```bash
curl -X POST http://localhost:8000/auth/verify-otp-register \
  -H "Content-Type: application/json" \
  -d '{
    "email":"test@example.com",
    "otp":"123456",
    "password":"MyPassword123"
  }'
```

### Login
```bash
curl -X POST http://localhost:8000/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"test@example.com","password":"MyPassword123"}'
```

---

## Development Mode vs Production

### Development Mode (ENV=development)
- OTP prints to console
- No real email required
- Perfect for testing
- Look for: `📧 OTP EMAIL TO user@example.com: 123456`

### Production Mode (ENV=production)  
- Requires valid SMTP credentials
- Sends real emails
- Set environment variables:
  ```
  ENV=production
  EMAIL_SMTP_SERVER=smtp.gmail.com
  EMAIL_SMTP_PORT=587
  EMAIL_SENDER=your-email@gmail.com
  EMAIL_PASSWORD=your-app-password
  ```

---

## Quick Integration Example (JavaScript/Fetch)

```javascript
// Step 1: Send OTP
const sendOTP = async (email) => {
  const res = await fetch('http://localhost:8000/auth/send-otp', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email })
  });
  return res.json();
};

// Step 2: Register with OTP
const registerWithOTP = async (email, otp, password) => {
  const res = await fetch('http://localhost:8000/auth/verify-otp-register', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, otp, password })
  });
  return res.json();
};

// Step 3: Login
const login = async (email, password) => {
  const res = await fetch('http://localhost:8000/auth/login', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password })
  });
  return res.json();
};
```
