import os
import boto3
import pymysql

EXPECTED_COUNT = 55209

s3 = boto3.client("s3", region_name="us-east-1")

response = s3.get_object(
    Bucket=os.environ["IMPORT_BUCKET"],
    Key="properties_sanitized.sql"
)

sql = response["Body"].read().decode("utf-8")

print("SQL file downloaded from S3 successfully")

conn = pymysql.connect(
    host=os.environ["DB_HOST"],
    user=os.environ["DB_USER"],
    password=os.environ["DB_PASSWORD"],
    database=os.environ["DB_NAME"],
    port=3306,
    charset="utf8mb4",
    connect_timeout=10
)

try:
    with conn.cursor() as cursor:
        cursor.execute("SELECT COUNT(*) FROM Properties")

        if cursor.fetchone()[0] != 0:
            raise RuntimeError("Target table is not empty")

        imported_statements = 0

        for line in sql.splitlines():
            if line.startswith("INSERT INTO `Properties` VALUES "):
                if not line.rstrip().endswith(";"):
                    raise RuntimeError("Unexpected SQL format")

                cursor.execute(line)
                imported_statements += 1

        cursor.execute("SELECT COUNT(*) FROM Properties")
        total = cursor.fetchone()[0]

        if total != EXPECTED_COUNT:
            raise RuntimeError("Unexpected record count")

        conn.commit()

        print("Data import successful")
        print("INSERT statements:", imported_statements)
        print("Total records:", total)

except Exception as exc:
    conn.rollback()
    print("Data import failed:", type(exc).__name__)
    raise SystemExit(1) from None

finally:
    conn.close()