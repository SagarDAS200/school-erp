from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..db import get_db
from ..models import Attendance, Mark, Role, SchoolClass, User
from ..schemas import AttendanceIn, MarkIn
from ..security import require
from .records import academic_record

router = APIRouter(prefix="/teacher", tags=["teacher"])
teacher_only = require(Role.teacher)


def own_student(student_id: int, teacher: User = Depends(teacher_only), db: Session = Depends(get_db)) -> User:
    """A teacher may only touch students in a class assigned to them."""
    student = db.scalar(
        select(User)
        .join(SchoolClass, User.class_id == SchoolClass.id)
        .where(User.id == student_id, User.role == Role.student, SchoolClass.teacher_id == teacher.id)
    )
    if student is None:
        # Same answer for "missing" and "not yours", so IDs cannot be probed.
        raise HTTPException(404, "Student not found in your classes")
    return student


@router.get("/classes")
def my_classes(teacher: User = Depends(teacher_only), db: Session = Depends(get_db)):
    classes = db.scalars(select(SchoolClass).where(SchoolClass.teacher_id == teacher.id).order_by(SchoolClass.name))
    return [
        {
            "id": c.id,
            "name": c.name,
            "students": [{"id": s.id, "name": s.name, "email": s.email} for s in c.students],
        }
        for c in classes
    ]


@router.get("/students/{student_id}")
def student_record(student: User = Depends(own_student), db: Session = Depends(get_db)):
    return {"id": student.id, "name": student.name, **academic_record(db, student.id)}


@router.put("/students/{student_id}/marks")
def save_mark(data: MarkIn, student: User = Depends(own_student), db: Session = Depends(get_db)):
    mark = db.scalar(select(Mark).where(Mark.student_id == student.id, Mark.subject == data.subject))
    if mark:
        mark.score = data.score
    else:
        db.add(Mark(student_id=student.id, **data.model_dump()))
    db.commit()
    return academic_record(db, student.id)


@router.put("/students/{student_id}/attendance")
def save_attendance(data: AttendanceIn, student: User = Depends(own_student), db: Session = Depends(get_db)):
    day = db.scalar(select(Attendance).where(Attendance.student_id == student.id, Attendance.date == data.date))
    if day:
        day.present = data.present
    else:
        db.add(Attendance(student_id=student.id, **data.model_dump()))
    db.commit()
    return academic_record(db, student.id)
