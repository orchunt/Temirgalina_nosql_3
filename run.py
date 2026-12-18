"""Run each statement separately against local Neo4j 5.18."""
import base64
import getpass
import json
import os
import re
import sys
import urllib.request
from pathlib import Path

os.chdir(Path(__file__).resolve().parent)
def query(statement, password):
    data = json.dumps({"statements":[{"statement":statement}]}).encode()
    req = urllib.request.Request("http://localhost:7474/db/neo4j/tx/commit", data, {"Content-Type":"application/json"})
    if password:
        token = base64.b64encode(("neo4j:"+password).encode()).decode()
        req.add_header("Authorization","Basic "+token)
    with urllib.request.urlopen(req,timeout=1800) as response:
        body = json.load(response)
    if body["errors"]:
        raise RuntimeError(body["errors"])
    res = body["results"][0]
    rows = [d["row"] for d in res["data"]]
    result = {"columns":res["columns"],"count":len(rows),"rows":rows[:20]}
    return result

def run(part,password):
    path = next(Path("queries").glob(f"part{part}*.cypher"))
    sql = re.sub(r"(?m)^\s*//.*$", "", path.read_text(encoding="utf-8"))
    records = []
    for i,stmt in enumerate(filter(None,map(str.strip,sql.split(";"))),1):
        res = query(stmt,password)
        records.append(res)
        print(part,i,res["count"],str(res["rows"][:1])[:170],flush=True)
        if "failedOperations" in res["columns"] and res["rows"][0][2:4] != [1000209,0]:
            raise RuntimeError(res)
    Path("results").mkdir(exist_ok=True)
    Path(f"results/part{part}.json").write_text(json.dumps(records,ensure_ascii=False,indent=2),encoding="utf-8")

if __name__=="__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    pwd=os.getenv("NEO4J_PASSWORD") or getpass.getpass("Neo4j password: ")
    for p in sys.argv[1:] or ["2","3","4","5"]:
        if p not in ("2","3","4","5"):
            raise ValueError(p)
        run(p,pwd)
