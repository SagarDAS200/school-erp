import datetime as dt

from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator

from .models import Role


class Input(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True, extra="forbid")


def check_password(value: str | None) -> str | None:
    # bcrypt only reads the first 72 bytes.
    if value is not None and len(value.encode()) > 72:
        raise ValueError("Password is too long")
    return value


class LoginIn(Input):
    email: EmailStr
    password: str = Field(min_length=1, max_length=72)
    _pw = field_validator("password")(check_password)


class UserCreate(Input):
    name: str = Field(min_length=2, max_length=100)
    email: EmailStr
    password: str = Field(min_length=8, max_length=72)
    role: Role
    class_id: int | None = None
    _pw = field_validator("password")(check_password)


class UserUpdate(Input):
    name: str | None = Field(None, min_length=2, max_length=100)
    password: str | None = Field(None, min_length=8, max_length=72)
    is_active: bool | None = None
    class_id: int | None = None
    _pw = field_validator("password")(check_password)


class UserOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    name: str
    email: str
    role: Role
    is_active: bool
    class_id: int | None


class TokenOut(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserOut


class ClassIn(Input):
    name: str = Field(min_length=1, max_length=50)
    teacher_id: int | None = None


class MarkIn(Input):
    subject: str = Field(min_length=1, max_length=50)
    score: int = Field(ge=0, le=100)


class AttendanceIn(Input):
    date: dt.date
    present: bool

    @field_validator("date")
    @classmethod
    def not_future(cls, value: dt.date) -> dt.date:
        # Allow one day of slack: the server runs in UTC, the school may be ahead.
        if value > dt.date.today() + dt.timedelta(days=1):
            raise ValueError("Attendance cannot be marked for a future date")
        return value
