import os
import pymysql

from flask import Flask, jsonify, request

app = Flask(__name__)


def load_properties():
    connection = pymysql.connect(
        host=os.environ["DB_HOST"],
        user=os.environ["DB_USER"],
        password=os.environ["DB_PASSWORD"],
        database=os.environ["DB_NAME"],
        port=3306,
        connect_timeout=5,
        cursorclass=pymysql.cursors.DictCursor
    )

    try:
        with connection.cursor() as cursor:
            cursor.execute("""
                SELECT L_ListingID, L_City, L_Keyword2,
                       LM_Dec_3, LM_Int2_3,
                       L_SystemPrice, L_Status
                FROM Properties
            """)
            rows = cursor.fetchall()

            return [
                {
                    key: str(value) if value is not None else ""
                    for key, value in row.items()
                }
                for row in rows
            ]
    finally:
        connection.close()


@app.route("/health")
def health():
    return jsonify(status="ok", version="1.1")


@app.route("/properties")
def list_properties():
    city = request.args.get("city")
    rows = load_properties()
    if city:
        rows = [r for r in rows if r.get("L_City", "").lower() == city.lower()]
    return jsonify(rows[:50])


@app.route("/properties/<listing_id>")
def get_property(listing_id):
    rows = load_properties()
    match = next((r for r in rows if r.get("L_ListingID") == listing_id), None)
    if not match:
        return jsonify(error="not found"), 404
    return jsonify(match)


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080)