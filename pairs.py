"""Compute co-ratings in blocks, keeping only the strongest 50,000 pairs."""
import csv
import heapq
from itertools import islice
import os
from pathlib import Path
import numpy as np
from scipy.sparse import csr_matrix

os.chdir(Path(__file__).resolve().parent)
u,m,r = np.loadtxt("import/ratings.csv", delimiter=",", skiprows=1,
                   usecols=(0,1,2), dtype=np.int32, unpack=True)
liked = r >= 4
A = csr_matrix((np.ones(liked.sum(),dtype=np.int32),(u[liked],m[liked])),
               shape=(u.max()+1,m.max()+1))
if A.max()>1:
    raise ValueError("Repeated user/movie pairs")

def pairs(matrix, path, limit=50000):
    best = []
    transpose = matrix.T.tocsr()
    for start in range(0,matrix.shape[0],256):
        block = (matrix[start:start+256] @ transpose).tocoo()
        i,j,w = block.row+start,block.col,block.data
        keep = i < j
        i,j,w = i[keep],j[keep],w[keep]
        order = np.lexsort((j,i,-w))[:limit]
        candidates = zip(w[order].tolist(),(-i[order]).tolist(),(-j[order]).tolist())
        best = list(islice(heapq.merge(best,candidates,reverse=True),limit))
    with open(path,"w",encoding="utf-8",newline="") as f:
        out=csv.writer(f)
        out.writerow(["a","b","weight"])
        out.writerows((-a,-b,v) for v,a,b in best)
    print(path,len(best),best[0][0],best[-1][0])

movies=A.T.tocsr().multiply((np.bincount(m,minlength=A.shape[1])>20)[:,None]).tocsr()
movies.eliminate_zeros()
pairs(movies,"import/movie_pairs.csv")
pairs(A,"import/user_pairs.csv")
