import os
import psycopg2
import redis
from flask import Flask, jsonify

app = Flask(__name__)


def get_db_password():
    secret_file = os.getenv("DB_PASSWORD_FILE")
    if secret_file and os.path.exists(secret_file):
        with open(secret_file, "r", encoding="utf-8") as f:
            return f.read().strip()
    return os.getenv("DB_PASSWORD", "devpass")


def get_db():
    return psycopg2.connect(
        host=os.getenv("DB_HOST", "db"),
        dbname=os.getenv("DB_NAME", "novacart"),
        user=os.getenv("DB_USER", "novauser"),
        password=get_db_password(),
    )


def get_cache():
    return redis.Redis(
        host=os.getenv("REDIS_HOST", "cache"),
        port=int(os.getenv("REDIS_PORT", "6379")),
        decode_responses=True,
    )


@app.route("/")
def home():
    return jsonify({"service": "NovaCart API", "status": "running"}), 200


@app.route("/health")
def health():
    try:
        conn = get_db()
        conn.close()
        get_cache().ping()
        return jsonify({"status": "healthy"}), 200
    except Exception as exc:
        return jsonify({"status": "unhealthy", "error": str(exc)}), 500


@app.route("/items", methods=["GET", "POST"])
def items():
    conn = get_db()
    cur = conn.cursor()
    cur.execute("CREATE TABLE IF NOT EXISTS items (id SERIAL PRIMARY KEY, name TEXT NOT NULL);")
    cur.execute("INSERT INTO items (name) VALUES ('commande-novacart');")
    conn.commit()
    cur.execute("SELECT COUNT(*) FROM items;")
    db_count = cur.fetchone()[0]
    cur.close()
    conn.close()

    cache_hits = get_cache().incr("hits")
    return jsonify({"db_items_count": db_count, "redis_cache_hits": cache_hits}), 200


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=os.getenv("FLASK_DEBUG", "0") == "1")
