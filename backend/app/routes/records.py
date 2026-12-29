from sqlalchemy import select
from sqlalchemy.orm import Session

from ..models import Attendance, Mark


def academic_record(db: Session, student_id: int) -> dict:
    marks = db.scalars(select(Mark).where(Mark.student_id == student_id).order_by(Mark.subject)).all()
    days = db.scalars(
        select(Attendance).where(Attendance.student_id == student_id).order_by(Attendance.date.desc())
    ).all()
    return {
        "marks": [{"subject": m.subject, "score": m.score} for m in marks],
        "attendance": [{"date": a.date.isoformat(), "present": a.present} for a in days],
        "attendance_percent": round(100 * sum(a.present for a in days) / len(days)) if days else None,
    }
