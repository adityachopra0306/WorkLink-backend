from app.database import db
from pymongo import ReturnDocument

counters = db["counters"]


def get_next_sequence(sequence_name: str) -> int:
    result = counters.find_one_and_update(
        {"_id": sequence_name},
        {"$inc": {"seq": 1}},
        upsert=True,
        return_document=ReturnDocument.AFTER,
    )

    return int(result["seq"])
