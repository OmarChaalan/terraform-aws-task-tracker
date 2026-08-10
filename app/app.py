import os
from datetime import datetime
from urllib.parse import quote_plus

from flask import Flask, redirect, render_template, request, url_for
from flask_sqlalchemy import SQLAlchemy

app = Flask(__name__)


# ---------------------------------------------------------
# Database configuration
# ---------------------------------------------------------
# Local development:
#   Uses DATABASE_URL when provided.
#   Otherwise falls back to SQLite.
#
# ECS Fargate:
#   Receives DB_HOST, DB_PORT, DB_NAME, DB_USER,
#   and DB_PASSWORD through ECS environment/secrets.
# ---------------------------------------------------------

database_url = os.getenv("DATABASE_URL")

if not database_url:
    db_host = os.getenv("DB_HOST")
    db_port = os.getenv("DB_PORT", "3306")
    db_name = os.getenv("DB_NAME")
    db_user = os.getenv("DB_USER")
    db_password = os.getenv("DB_PASSWORD")

    if all([db_host, db_name, db_user, db_password]):
        database_url = (
            f"mysql+pymysql://{quote_plus(db_user)}:"
            f"{quote_plus(db_password)}@"
            f"{db_host}:{db_port}/{db_name}"
        )
    else:
        database_url = "sqlite:///task_tracker.db"


app.config["SQLALCHEMY_DATABASE_URI"] = database_url
app.config["SQLALCHEMY_TRACK_MODIFICATIONS"] = False

db = SQLAlchemy(app)


# ---------------------------------------------------------
# Models
# ---------------------------------------------------------

class User(db.Model):
    __tablename__ = "users"

    id = db.Column(db.Integer, primary_key=True)
    name = db.Column(db.String(100), nullable=False, unique=True)

    tasks = db.relationship(
        "Task",
        back_populates="user",
        cascade="all, delete-orphan",
    )


class Task(db.Model):
    __tablename__ = "tasks"

    id = db.Column(db.Integer, primary_key=True)

    user_id = db.Column(
        db.Integer,
        db.ForeignKey("users.id"),
        nullable=False,
    )

    title = db.Column(db.String(255), nullable=False)

    is_complete = db.Column(
        db.Boolean,
        nullable=False,
        default=False,
    )

    created_at = db.Column(
        db.DateTime,
        nullable=False,
        default=datetime.utcnow,
    )

    user = db.relationship(
        "User",
        back_populates="tasks",
    )


# ---------------------------------------------------------
# Health check
# ---------------------------------------------------------

@app.route("/health")
def health():
    return "OK", 200


# ---------------------------------------------------------
# Main page
# ---------------------------------------------------------

@app.route("/", methods=["GET"])
def index():
    selected_user_id = request.args.get("user_id", type=int)
    status = request.args.get("status", "all")

    users = User.query.order_by(User.name.asc()).all()

    query = Task.query.order_by(Task.created_at.desc())

    if selected_user_id:
        query = query.filter(
            Task.user_id == selected_user_id
        )

    if status == "open":
        query = query.filter(
            Task.is_complete.is_(False)
        )

    elif status == "completed":
        query = query.filter(
            Task.is_complete.is_(True)
        )

    tasks = query.all()

    return render_template(
        "index.html",
        users=users,
        tasks=tasks,
        selected_user_id=selected_user_id,
        status=status,
    )


# ---------------------------------------------------------
# Users
# ---------------------------------------------------------

@app.route("/users", methods=["POST"])
def create_user():
    name = request.form.get("name", "").strip()

    if name and not User.query.filter_by(name=name).first():
        db.session.add(
            User(name=name)
        )

        db.session.commit()

    return redirect(
        url_for("index")
    )


# ---------------------------------------------------------
# Tasks
# ---------------------------------------------------------

@app.route("/tasks", methods=["POST"])
def create_task():
    title = request.form.get("title", "").strip()
    user_id = request.form.get("user_id", type=int)

    if (
        title
        and user_id
        and db.session.get(User, user_id)
    ):
        db.session.add(
            Task(
                title=title,
                user_id=user_id,
            )
        )

        db.session.commit()

    return redirect(
        url_for(
            "index",
            user_id=user_id,
        )
    )


@app.route(
    "/tasks/<int:task_id>/toggle",
    methods=["POST"],
)
def toggle_task(task_id):
    task = db.get_or_404(Task, task_id)

    task.is_complete = not task.is_complete

    db.session.commit()

    return redirect(
        request.referrer
        or url_for("index")
    )


@app.route(
    "/tasks/<int:task_id>/edit",
    methods=["POST"],
)
def edit_task(task_id):
    task = db.get_or_404(Task, task_id)

    title = request.form.get(
        "title",
        "",
    ).strip()

    if title:
        task.title = title
        db.session.commit()

    return redirect(
        request.referrer
        or url_for("index")
    )


@app.route(
    "/tasks/<int:task_id>/delete",
    methods=["POST"],
)
def delete_task(task_id):
    task = db.get_or_404(Task, task_id)

    db.session.delete(task)
    db.session.commit()

    return redirect(
        request.referrer
        or url_for("index")
    )


# ---------------------------------------------------------
# Database initialization
# ---------------------------------------------------------

with app.app_context():
    db.create_all()


# ---------------------------------------------------------
# Local Flask development server
# ---------------------------------------------------------

if __name__ == "__main__":
    app.run(
        host="0.0.0.0",
        port=5000,
        debug=False,
    )