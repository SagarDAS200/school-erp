from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from ..db import get_db
from ..models import Role, SchoolClass, User
from ..security import require
from .records import academic_record

router = APIRouter(prefix="/student", tags=["student"])


@router.get("/dashboard")
def dashboard(student: User = Depends(require(Role.student)), db: Session = Depends(get_db)):
    # The ID comes from the token, never from the request.
    school_class = db.get(SchoolClass, student.class_id) if student.class_id else None
    return {
        "name": student.name,
        "email": student.email,
        "class_name": school_class.name if school_class else None,
        "teacher_name": school_class.teacher.name if school_class and school_class.teacher else None,
        **academic_record(db, student.id),
    }
