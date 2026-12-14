import os
import pymysql

conn = pymysql.connect(
    host=os.environ["DB_HOST"],
    user=os.environ["DB_USER"],
    password=os.environ["DB_PASSWORD"],
    database=os.environ["DB_NAME"],
    port=3306,
    connect_timeout=10
)

try:
    with conn.cursor() as cursor:
        cursor.execute("""
            CREATE TABLE IF NOT EXISTS Properties (
                L_ListingID VARCHAR(255) NOT NULL,
                L_City VARCHAR(50),
                L_Keyword2 INT,
                LM_Dec_3 DECIMAL(4,1),
                LM_Int2_3 INT,
                L_SystemPrice INT,
                L_Status VARCHAR(50),
                PRIMARY KEY (L_ListingID)
            )
        """)

        cursor.execute("SELECT COUNT(*) FROM Properties")

        print("RDS connection successful")
        print("Properties table ready")
        print("Total records:", cursor.fetchone()[0])

    conn.commit()

finally:
    conn.close()