"""Cross-check the recommendation query against the original converted data."""
import csv
import json
import os
import sqlite3
from pathlib import Path

os.chdir(Path(__file__).resolve().parent)
db = sqlite3.connect(":memory:")
db.executescript("""
CREATE TABLE movies(movie_id INTEGER PRIMARY KEY, title TEXT, year INTEGER);
CREATE TABLE ratings(user_id INTEGER, movie_id INTEGER, rating INTEGER, ts INTEGER,
                     PRIMARY KEY(user_id, movie_id));
""")
with open("import/movies.csv", encoding="utf-8", newline="") as f:
    db.executemany("INSERT INTO movies VALUES (?,?,?)",
                   ((r["movieId"],r["title"][:-6].strip(),r["title"][-5:-1]) for r in csv.DictReader(f)))
with open("import/ratings.csv", encoding="utf-8", newline="") as f:
    rows = csv.reader(f)
    next(rows)
    db.executemany("INSERT INTO ratings VALUES (?,?,?,?)",rows)
db.execute("CREATE INDEX by_movie ON ratings(movie_id, rating, user_id)")
sql=Path("queries/recommend.sql").read_text(encoding="utf-8")
actual = [list(row) for row in db.execute(sql)]
expected = json.loads(Path("results/part3.json").read_text(encoding="utf-8"))[4]["rows"]
Path("results/sql.json").write_text(json.dumps(actual,ensure_ascii=False,indent=2),encoding="utf-8")
if actual != expected or len(actual)!=10:
    raise ValueError((actual,expected))
print("Neo4j = SQLite: 10/10")
