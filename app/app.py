
from flask import Blueprint, request, jsonify
from app import db
from app.models import Task

tasks = Blueprint("tasks", __name__)


@tasks.route("/tasks", methods=["POST"])
def create_task():

    data = request.get_json(silent=True) or {}

    if not data.get("title"):
        return jsonify({"error": "Task title is required"}), 400

    task = Task(
        title=data["title"],
        description=data.get("description", "")
    )

    db.session.add(task)
    db.session.commit()

    return jsonify(task.to_dict()), 201


@tasks.route("/tasks", methods=["GET"])
def get_tasks():

    all_tasks = Task.query.order_by(Task.id).all()

    return jsonify([task.to_dict() for task in all_tasks]), 200


@tasks.route("/tasks/<int:task_id>", methods=["GET"])
def get_task(task_id):

    task = db.session.get(Task, task_id)

    if not task:
        return jsonify({"error": "Task not found"}), 404

    return jsonify(task.to_dict()), 200


@tasks.route("/tasks/<int:task_id>", methods=["PUT"])
def update_task(task_id):

    task = db.session.get(Task, task_id)

    if not task:
        return jsonify({"error": "Task not found"}), 404

    data = request.get_json(silent=True) or {}

    if "title" in data:
        if not data["title"]:
            return jsonify({"error": "Title cannot be empty"}), 400
        task.title = data["title"]

    if "description" in data:
        task.description = data["description"]

    if "completed" in data:
        task.completed = data["completed"]

    db.session.commit()

    return jsonify(task.to_dict()), 200


@tasks.route("/tasks/<int:task_id>", methods=["DELETE"])
def delete_task(task_id):

    task = db.session.get(Task, task_id)

    if not task:
        return jsonify({"error": "Task not found"}), 404

    db.session.delete(task)
    db.session.commit()

    return jsonify({"message": "Task deleted successfully"}), 200



@tasks.route("/health", methods=["GET"])
def health():

    try:
        db.session.execute(db.text("SELECT 1"))
        return jsonify({
            "status": "healthy",
            "database": "connected"
        }), 200

    except Exception:
        db.session.rollback()
        return jsonify({
            "status": "unhealthy",
            "database": "disconnected"
        }), 503

