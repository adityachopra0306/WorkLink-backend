from pymongo import MongoClient
import redis
from app.config import MONGO_URL, DB_NAME, REDIS_HOST, REDIS_PORT

mongo_client = MongoClient(MONGO_URL)
db = mongo_client[DB_NAME]

redis_client = redis.Redis(
    host=REDIS_HOST,
    port=REDIS_PORT,
    decode_responses=True
)