"""Convert the original GroupLens archive without extracting private demographic data to disk."""
import csv
import hashlib
import io
import os
import re
import urllib.request
import zipfile
from pathlib import Path

os.chdir(Path(__file__).resolve().parent)
archive = Path("ml-1m.zip")
url = "https://files.grouplens.org/datasets/movielens/ml-1m.zip"
if not archive.exists():
    urllib.request.urlretrieve(url, "ml-1m.zip.part")
    Path("ml-1m.zip.part").replace(archive)
if hashlib.sha256(archive.read_bytes()).hexdigest() != "a6898adb50b9ca05aa231689da44c217cb524e7ebd39d264c56e2832f2c54e20":
    raise ValueError("Unexpected ml-1m.zip. Check the GroupLens download.")
Path("import").mkdir(exist_ok=True)
files = {
    "movies": ("movieId,title,genres", 3883),
    "users": ("userId,gender,age,occupation", 6040),
    "ratings": ("userId,movieId,rating,timestamp", 1000209)
}
with zipfile.ZipFile(archive) as z:
    for name, (fields, expected) in files.items():
        header = fields.split(",")
        target = Path("import", name+".csv")
        tmp = target.with_suffix(".tmp")
        count = 0
        with z.open("ml-1m/"+name+".dat") as src, tmp.open("w", encoding="utf-8", newline="") as dst:
            out = csv.writer(dst)
            out.writerow(header)
            for count, line in enumerate(io.TextIOWrapper(src, encoding="latin-1"), 1):
                row = line.rstrip("\r\n").split("::")
                if len(row) != len(header) + int(name == "users"):
                    raise ValueError((name, count))
                if name == "movies" and not re.search(r"\(\d{4}\)$", row[1]):
                    raise ValueError(("year", count))
                if name == "ratings" and not 1 <= int(row[2]) <= 5:
                    raise ValueError(("rating", count))
                out.writerow(row[:len(header)])
        if count != expected:
            raise ValueError((name, count, expected))
        tmp.replace(target)
        print(name, count)
