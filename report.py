"""Render the saved Neo4j query results as a self-contained local HTML report."""
import json
import math
import os
from html import escape
from pathlib import Path

os.chdir(Path(__file__).resolve().parent)
def read(n):
    return json.loads(Path(f"results/part{n}.json").read_text(encoding="utf-8"))

def table(res,limit=10):
    def cell(x):
        return escape(" → ".join(map(str,x)) if isinstance(x,list) else str(x))
    title = "".join(f"<th>{cell(x)}</th>" for x in res["columns"])
    rows = "".join("<tr>"+"".join(f"<td>{cell(x)}</td>" for x in row)+"</tr>" for row in res["rows"][:limit])
    return f"<table><thead><tr>{title}</tr></thead><tbody>{rows}</tbody></table>"

html = ['''<!doctype html><html lang="uk"><meta charset="utf-8"><title>MovieLens 1M | Neo4j</title>
<style>
*{box-sizing:border-box}body{background:#e8efef;color:#11364a;font:18px Arial,sans-serif;margin:0}
section{max-width:1160px;background:white;padding:32px 40px;margin:22px auto;border-top:7px solid #09786f}
header{display:flex;justify-content:space-between;color:#09786f;font:bold 15px monospace;letter-spacing:1px}
h2{margin:20px 0;font-size:29px}table{border-collapse:collapse;width:100%;margin-top:16px}td,th{padding:12px;text-align:right;border-bottom:1px solid #dce8ea}
td:first-child,th:first-child,td:last-child:not(:nth-child(4)){text-align:left}th{background:#153d51;color:white;font:16px monospace}tr:nth-child(even){background:#eff6f6}
footer{margin-top:18px;color:#456373;font-size:16px;line-height:1.45}svg{display:block;width:100%}text{font:bold 16px Arial;text-anchor:middle;fill:#133746}
</style><body>''']
def card(key, label, title, content, note):
    html.append(f'<section id="{key}"><header><span>MOVIELENS 1M &nbsp; / &nbsp; NEO4J 5.18</span>{label}</header><h2>{title}</h2>{content}<footer>{note}</footer></section>')

queries=read(3)
titles=['Трилери із середнім балом понад 4','Користувачі з понад 50 п’ятірками','Спільні вподобання користувачів 1 і 2','Оцінки за жанрами','Рекомендації для користувача 1','Найкоротші шляхи через оцінені фільми']
for i,title in enumerate(titles):
    data=dict(queries[i])
    if i==5:
        data["rows"]=data["rows"]+queries[6]["rows"]
        data["count"]=2
    card(f'q{i+1}',f'CYPHER / 0{i+1}',title,table(data),f'part3.cypher &nbsp; · &nbsp; Показано {min(10,data["count"])} з {data["count"]} рядків')
def line(x,y,u,v,w=3,color='#89b9bd'):
    return f'<line x1="{x}" y1="{y}" x2="{u}" y2="{v}" stroke="{color}" stroke-width="{w}"/>'
def text(x,y,label):
    return f'<text x="{x}" y="{y}" stroke="white" stroke-width="5" paint-order="stroke">{escape(str(label))}</text>'
def box(x,y,label,col='#c4ebe2',width=156):
    return f'<rect x="{x-width/2}" y="{y-21}" width="{width}" height="42" rx="20" fill="{col}"/><text x="{x}" y="{y+6}">{escape(str(label))}</text>'
def svg(h,body):
    return f'<svg viewBox="0 0 1080 {h}">{body}</svg>'
g=read(5)
pr=g[4]['rows']
coords=[(270,45),(270,330),(110,188),(425,190),(820,43),(820,332),(675,187),(977,189)]
nodes=[pr[i][0] for i in [1,2,3,8,5,4,0,7]]
labels=['Star Wars IV','Star Wars V','Raiders…','The Matrix','Silence…','Fargo','American Beauty','Shawshank…']
edges=''
for a,b,w in g[5]['rows']:
    if a in nodes and b in nodes:
        x,y=coords[nodes.index(a)]
        u,v=coords[nodes.index(b)]
        edges+=line(x,y,u,v,w/320)+text((x+u)/2,(y+v)/2+5,w)
for i,(x,y) in enumerate(coords):
    edges+=box(x,y,labels[i],width=174)
card('pr','GDS / 01','PageRank та спільні високі оцінки',svg(375,edges)+table(g[4],5),'Фрагмент із 16 найсильніших пар. Число на ребрі показує, скільки людей поставили обом фільмам 4 або 5. Таблиця містить перші п’ять позицій PageRank.')
communities=g[12]['rows']
where={r[0]:xy for r,xy in zip(communities,[(540,66),(225,254),(855,254)])}
edges=''
for a,b,w in g[19]['rows']:
    x,y=where[a]
    u,v=where[b]
    if a!=b:
        edges+=line(x,y,u,v,1+math.sqrt(w)/11)+text((x+u)/2,(y+v)/2+6,w)
    else:
        edges+=text(x,y+47,f'{w} внутрішніх')
for a,n,_ in communities:
    edges+=box(*where[a],f'{a}  ·  {n} осіб',width=180)
card('lv','GDS / 02','Louvain • зв’язки між спільнотами',svg(320,edges)+table(g[12]),'Вузол об’єднує учасників однієї спільноти. Під вузлом наведено кількість внутрішніх зв’язків, на ребрі — зв’язки між групами. Ізольовані користувачі пропущені.')
paths=''
for i,row in enumerate(g[15]['rows']):
    y=35+i*66
    xs=[90+j*265 for j in range(len(row[-1]))]
    paths+=line(xs[0],y,xs[-1],y)+text(1000,y+5,row[3])
    for x,user in zip(xs,row[-1]):
        paths+=box(x,y,user,'#c4ebe2' if x in (xs[0],xs[-1]) else '#ffe2ad',120)
card('dj','GDS / 03','Dijkstra • маршрути та сумарна вартість',svg(270,paths)+table(g[15]),'Кожен рядок показує один шлях. Жовтим виділено проміжних користувачів. Вартість одного переходу дорівнює 1 / weight.')
Path('results/report.html').write_text('\n'.join(html)+'</body></html>',encoding='utf-8')
