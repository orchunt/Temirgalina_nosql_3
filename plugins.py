"""Fetch the two matching plugin versions before docker compose up."""
from pathlib import Path
from urllib.request import urlretrieve
from hashlib import sha256

plugins = Path(__file__).resolve().parent / "plugins"
plugins.mkdir(exist_ok=True)
files = {'https://github.com/neo4j/apoc/releases/download/5.18.0/apoc-5.18.0-core.jar': 'da1e2546af1476216c5f9fea89fd2f7ac38d585d56feb905854b3897034b18d4',
         'https://graphdatascience.ninja/neo4j-graph-data-science-2.6.3.jar': '74741ba4ae3f9e862d1dafcb339ccbf000f8e7f676f50b23e00449cff9166f70'}
for url,digest in files.items():
    target = plugins / url.split("/")[-1]
    if not target.exists() or sha256(target.read_bytes()).hexdigest()!=digest:
        temp = target.with_suffix(".part")
        urlretrieve(url,temp)
        if sha256(temp.read_bytes()).hexdigest()!=digest:
            raise ValueError(target.name)
        temp.replace(target)
    print(target.name, "OK")
