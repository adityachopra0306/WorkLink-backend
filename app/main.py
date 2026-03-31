from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import Response
from app.auth.auth_routes import router as auth_router
from app.user.user_routes import router as user_router
from app.work_routes import router as work_router
import time

app = FastAPI(
    title="Auth Backend API",
    description="Authentication and work management API",
    version="1.0.0"
)


@app.middleware("http")
async def log_requests(request: Request, call_next):
    method = request.method
    url = request.url.path
    query_params = str(request.url.query) if request.url.query else ""
    
    print(f"\n📥 REQUEST: {method} {url}" + (f"?{query_params}" if query_params else ""))
    
    start_time = time.time()
    
    try:
        response = await call_next(request)
        process_time = time.time() - start_time
        
        print(f"✅ RESPONSE: {response.status_code} - {url} ({process_time:.3f}s)")
        
        return response
    except Exception as e:
        process_time = time.time() - start_time
        print(f"❌ ERROR: {type(e).__name__} - {str(e)} - {url} ({process_time:.3f}s)")
        raise

origins = [
    "http://localhost",
    "http://localhost:3000",
    "http://localhost:8080",
    "http://127.0.0.1:3000",
    "http://127.0.0.1:8080",
]

app.add_middleware(
    CORSMiddleware,
    allow_origins=origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth_router, tags=["Auth"])
app.include_router(user_router, tags=["User"])
app.include_router(work_router, tags=["Work"])


@app.get("/", tags=["Health"])
def home():
    return {
        "status": "running",
        "message": "API is live",
        "endpoints": {
            "auth": ["/auth/register", "/auth/login"],
            "user": ["/user/profile", "/user/change-password"],
            "work": [
                "/work/users",
                "/work/worker-profile",
                "/work/workers/search",
                                "/work/workers/{worker_id}/stats",
                "/work/employer-profile",
                "/work/jobs",
                "/work/bookings",
                "/work/ratings",
                "/work/payments",
            ]
        }
    }


@app.get("/health", tags=["Health"])
def health_check():
    print("Health check endpoint called")
    return {"status": "healthy"}