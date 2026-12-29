"""Runs against a throwaway PostgreSQL database given by TEST_DATABASE_URL."""
import os

import pytest

os.environ["DATABASE_URL"] = os.environ["TEST_DATABASE_URL"]
os.environ.update(
    JWT_SECRET="test-secret-" * 4,
    ADMIN_EMAIL="admin@school.com",
    ADMIN_PASSWORD="Admin@12345",
    DEMO_PASSWORD="Demo@12345",
)

from fastapi.testclient import TestClient  # noqa: E402

from app.db import Base, engine  # noqa: E402
from app.main import app  # noqa: E402


@pytest.fixture()
def client():
    Base.metadata.drop_all(engine)
    with TestClient(app) as c:
        yield c


def auth(client, who, password="Demo@12345"):
    r = client.post("/auth/login", json={"email": f"{who}@school.com", "password": password})
    assert r.status_code == 200, r.text
    return {"Authorization": f"Bearer {r.json()['access_token']}"}


def admin_auth(client):
    return auth(client, "admin", "Admin@12345")


def test_login_and_tokens(client):
    bad = client.post("/auth/login", json={"email": "admin@school.com", "password": "wrong"})
    assert bad.status_code == 401
    assert client.get("/auth/me").status_code == 401
    assert client.get("/auth/me", headers={"Authorization": "Bearer junk"}).status_code == 401


@pytest.mark.parametrize(
    "who,path",
    [
        ("teacher", "/admin/users"),
        ("student", "/admin/users"),
        ("student", "/teacher/classes"),
        ("teacher", "/student/dashboard"),
    ],
)
def test_wrong_role_is_forbidden(client, who, path):
    assert client.get(path, headers=auth(client, who)).status_code == 403


def test_teacher_records_and_student_sees_them(client):
    teacher, student = auth(client, "teacher"), auth(client, "student")
    sid = client.get("/auth/me", headers=student).json()["id"]
    url = f"/teacher/students/{sid}"
    assert client.put(f"{url}/marks", headers=teacher, json={"subject": "Maths", "score": 91}).status_code == 200
    assert client.put(f"{url}/marks", headers=teacher, json={"subject": "Maths", "score": 95}).status_code == 200
    assert client.put(f"{url}/marks", headers=teacher, json={"subject": "Maths", "score": 101}).status_code == 422
    client.put(f"{url}/attendance", headers=teacher, json={"date": "2026-01-05", "present": True})
    data = client.get("/student/dashboard", headers=student).json()
    assert data["marks"] == [{"subject": "Maths", "score": 95}]
    assert data["attendance_percent"] == 100


def test_teacher_cannot_access_other_class(client):
    admin = admin_auth(client)
    client.post(
        "/admin/users",
        headers=admin,
        json={"name": "Other Teacher", "email": "other@school.com", "password": "Demo@12345", "role": "teacher"},
    )
    sid = client.get("/admin/users?role=student", headers=admin).json()[0]["id"]
    assert client.get(f"/teacher/students/{sid}", headers=auth(client, "other")).status_code == 404


def test_admin_management_and_deactivation(client):
    admin, student = admin_auth(client), auth(client, "student")
    me = client.get("/auth/me", headers=admin).json()
    assert client.delete(f"/admin/users/{me['id']}", headers=admin).status_code == 400
    sid = client.get("/auth/me", headers=student).json()["id"]
    assert client.patch(f"/admin/users/{sid}", headers=admin, json={"is_active": False}).status_code == 200
    assert client.get("/student/dashboard", headers=student).status_code == 401
    dup = {"name": "Dup", "email": "teacher@school.com", "password": "Demo@12345", "role": "teacher"}
    assert client.post("/admin/users", headers=admin, json=dup).status_code == 409
    assert client.post("/admin/classes", headers=admin, json={"name": "Class 10-A"}).status_code == 409
    teacher_id = client.get("/admin/users?role=teacher", headers=admin).json()[0]["id"]
    assert client.delete(f"/admin/users/{teacher_id}", headers=admin).status_code == 204
    assert client.get("/admin/classes", headers=admin).json()[0]["teacher_id"] is None
