from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..db import get_db
from ..models import Role, SchoolClass, User
from ..schemas import ClassIn, UserCreate, UserOut, UserUpdate
from ..security import hash_password, require

router = APIRouter(prefix="/admin", tags=["admin"], dependencies=[Depends(require(Role.admin))])


def get_or_404(db: Session, model, item_id: int):
    item = db.get(model, item_id)
    if item is None:
        raise HTTPException(404, "Not found")
    return item


def check_class(db: Session, class_id: int | None, role: Role):
    if class_id is None:
        return
    if role != Role.student:
        raise HTTPException(422, "Only students can be assigned to a class")
    get_or_404(db, SchoolClass, class_id)


def class_out(c: SchoolClass):
    return {
        "id": c.id,
        "name": c.name,
        "teacher_id": c.teacher_id,
        "teacher_name": c.teacher.name if c.teacher else None,
        "student_count": len(c.students),
    }


def check_teacher(db: Session, teacher_id: int | None):
    if teacher_id is not None and get_or_404(db, User, teacher_id).role != Role.teacher:
        raise HTTPException(422, "Selected user is not a teacher")


@router.get("/stats")
def stats(db: Session = Depends(get_db)):
    counts = dict(db.execute(select(User.role, func.count()).group_by(User.role)).all())
    return {
        "admins": counts.get(Role.admin, 0),
        "teachers": counts.get(Role.teacher, 0),
        "students": counts.get(Role.student, 0),
        "classes": db.scalar(select(func.count()).select_from(SchoolClass)),
    }


@router.get("/users", response_model=list[UserOut])
def list_users(role: Role | None = None, db: Session = Depends(get_db)):
    query = select(User).order_by(User.name)
    if role:
        query = query.where(User.role == role)
    return db.scalars(query).all()


@router.post("/users", response_model=UserOut, status_code=201)
def create_user(data: UserCreate, db: Session = Depends(get_db)):
    check_class(db, data.class_id, data.role)
    email = data.email.lower()
    if db.scalar(select(User).where(User.email == email)):
        raise HTTPException(409, "Email is already registered")
    user = User(
        name=data.name,
        email=email,
        role=data.role,
        class_id=data.class_id,
        password_hash=hash_password(data.password),
    )
    db.add(user)
    db.commit()
    return user


@router.patch("/users/{user_id}", response_model=UserOut)
def update_user(
    user_id: int,
    data: UserUpdate,
    db: Session = Depends(get_db),
    admin: User = Depends(require(Role.admin)),
):
    user = get_or_404(db, User, user_id)
    changes = data.model_dump(exclude_unset=True)
    if user.id == admin.id and changes.get("is_active") is False:
        raise HTTPException(400, "You cannot deactivate your own account")
    if "class_id" in changes:
        check_class(db, changes["class_id"], user.role)
        user.class_id = changes["class_id"]
    if changes.get("password"):
        user.password_hash = hash_password(changes["password"])
    if changes.get("name"):
        user.name = changes["name"]
    if changes.get("is_active") is not None:
        user.is_active = changes["is_active"]
    db.commit()
    return user


@router.delete("/users/{user_id}", status_code=204)
def delete_user(
    user_id: int,
    db: Session = Depends(get_db),
    admin: User = Depends(require(Role.admin)),
):
    if user_id == admin.id:
        raise HTTPException(400, "You cannot delete your own account")
    db.delete(get_or_404(db, User, user_id))
    db.commit()


@router.get("/classes")
def list_classes(db: Session = Depends(get_db)):
    return [class_out(c) for c in db.scalars(select(SchoolClass).order_by(SchoolClass.name))]


@router.post("/classes", status_code=201)
def create_class(data: ClassIn, db: Session = Depends(get_db)):
    check_teacher(db, data.teacher_id)
    school_class = SchoolClass(**data.model_dump())
    db.add(school_class)
    db.commit()
    return class_out(school_class)


@router.put("/classes/{class_id}")
def update_class(class_id: int, data: ClassIn, db: Session = Depends(get_db)):
    school_class = get_or_404(db, SchoolClass, class_id)
    check_teacher(db, data.teacher_id)
    school_class.name, school_class.teacher_id = data.name, data.teacher_id
    db.commit()
    db.refresh(school_class)
    return class_out(school_class)


@router.delete("/classes/{class_id}", status_code=204)
def delete_class(class_id: int, db: Session = Depends(get_db)):
    db.delete(get_or_404(db, SchoolClass, class_id))
    db.commit()
