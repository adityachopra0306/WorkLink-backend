from fastapi import APIRouter, HTTPException, Depends, Request
from app.schemas.user_schema import UserProfileResponse, ChangePasswordRequest
from app.auth.auth_dependency import get_current_user
from app.auth.auth_service import get_user_by_id, change_password

router = APIRouter(prefix="/user")


@router.get("/profile", response_model=UserProfileResponse)
async def get_profile(request: Request, user_id: str = Depends(get_current_user)):
    try:
        return get_user_by_id(user_id)
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


@router.post("/change-password")
async def change_pwd(data: ChangePasswordRequest, request: Request, user_id: str = Depends(get_current_user)):
    try:
        change_password(user_id, data.old_password, data.new_password)
        return {"message": "password changed"}
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))
