import smtplib
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart
from app.config import (
    EMAIL_USERNAME,
    EMAIL_SENDER,
    EMAIL_PASSWORD,
    EMAIL_SMTP_SERVER,
    EMAIL_SMTP_PORT,
    EMAIL_USE_STARTTLS,
    ENV
)


def send_otp_email(recipient_email: str, otp: str) -> bool:
    """
    Send OTP verification email to the recipient.
    Uses SMTP configuration from environment variables.
    """
    try:
        subject = "Your Worklink OTP Verification Code"
        
        # HTML email body
        body = f"""
        <html>
            <body style="font-family: Arial, sans-serif;">
                <h2>Worklink Email Verification</h2>
                <p>Your one-time password (OTP) for registration is:</p>
                <h1 style="color: #007bff; letter-spacing: 5px;">{otp}</h1>
                <p>This OTP is valid for 10 minutes.</p>
                <p style="color: #999; font-size: 12px;">If you didn't request this code, please ignore this email.</p>
            </body>
        </html>
        """
        
        # For development, print the OTP
        if ENV == "development":
            print(f"\n📧 OTP EMAIL TO {recipient_email}: {otp}\n")
            return True
        
        # For production, send via SMTP
        msg = MIMEMultipart("alternative")
        msg["Subject"] = subject
        msg["From"] = EMAIL_SENDER
        msg["To"] = recipient_email
        
        msg.attach(MIMEText(body, "html"))
        
        with smtplib.SMTP(EMAIL_SMTP_SERVER, EMAIL_SMTP_PORT) as server:
            if EMAIL_USE_STARTTLS:
                server.starttls()
            smtp_username = EMAIL_USERNAME or EMAIL_SENDER
            server.login(smtp_username, EMAIL_PASSWORD)
            server.sendmail(EMAIL_SENDER, recipient_email, msg.as_string())
        
        return True
    
    except Exception as e:
        print(f"❌ Email sending failed: {str(e)}")
        return False
