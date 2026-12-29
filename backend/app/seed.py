import os

from sqlalchemy import select
from sqlalchemy.orm import Session

from .models import Role, SchoolClass, User
from .security import hash_password


def _ensure(db: Session, name: str, email: str, password: str, role: Role) -> User:
    user = db.scalar(select(User).where(User.email == email.lower()))
    if user is None:
        user = User(name=name, email=email.lower(), password_hash=hash_password(password), role=role)
        db.add(user)
        db.flush()
    return user


def seed(db: Session) -> None:
    """Create the first admin (and optional demo data). Safe to run repeatedly."""
    email, password = os.getenv("ADMIN_EMAIL"), os.getenv("ADMIN_PASSWORD")
    if email and password:
        _ensure(db, "Administrator", email, password, Role.admin)

    demo = os.getenv("DEMO_PASSWORD")
    if demo:
        teacher = _ensure(db, "Demo Teacher", "teacher@school.com", demo, Role.teacher)
        student = _ensure(db, "Demo Student", "student@school.com", demo, Role.student)
        if db.scalar(select(SchoolClass).where(SchoolClass.name == "Class 10-A")) is None:
            school_class = SchoolClass(name="Class 10-A", teacher_id=teacher.id)
            db.add(school_class)
            db.flush()
            student.class_id = school_class.id
    db.commit()
