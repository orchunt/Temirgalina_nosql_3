// Запускати на окремій БД MovieLens. Прибираємо тимчасові проєкції після перерваного запуску.
UNWIND ['userSimilarity','movieGraph'] AS graph
CALL gds.graph.drop(graph,false) YIELD graphName RETURN graphName;

MATCH ()-[e:SIMILAR|CO_RATED]->() DELETE e;

LOAD CSV WITH HEADERS FROM 'file:///movie_pairs.csv' AS row
MATCH (a:Movie {movieId:toInteger(row.a)}), (b:Movie {movieId:toInteger(row.b)})
MERGE (a)-[e:CO_RATED]->(b)
SET e.weight=toInteger(row.weight)
RETURN count(e) AS pairs, min(e.weight) AS minWeight, max(e.weight) AS maxWeight;

CALL gds.graph.project(
  'movieGraph',
  'Movie',
  { CO_RATED: { orientation: 'UNDIRECTED', properties: 'weight' } }
)
YIELD graphName, nodeCount, relationshipCount
RETURN graphName, nodeCount, relationshipCount;

CALL gds.pageRank.stream('movieGraph', {
  relationshipWeightProperty: 'weight',
  dampingFactor: 0.85,
  maxIterations: 20
})
YIELD nodeId, score
WITH gds.util.asNode(nodeId) AS m, score
WHERE COUNT { (m)-[:CO_RATED]-() } > 0
RETURN m.title AS title, m.year AS year,
       round(score, 3) AS pageRank,
       COUNT { (m)<-[:RATED]-() } AS numRatings,
       COUNT { (m)-[:CO_RATED]-() } AS coRatedNeighbours
ORDER BY score DESC
LIMIT 15;

MATCH (m:Movie)-[c:CO_RATED]->(n:Movie)
RETURN m.title AS filmA,n.title AS filmB,c.weight AS weight ORDER BY weight DESC,filmA,filmB LIMIT 16;

CALL gds.graph.drop('movieGraph') YIELD graphName RETURN graphName;

MATCH ()-[co:CO_RATED]-() DELETE co;

LOAD CSV WITH HEADERS FROM 'file:///user_pairs.csv' AS row
MATCH (a:User {userId:toInteger(row.a)}), (b:User {userId:toInteger(row.b)})
MERGE (a)-[e:SIMILAR]->(b)
SET e.weight=toInteger(row.weight), e.cost=1.0/toInteger(row.weight)
RETURN count(e) AS pairs, min(e.weight) AS minWeight, max(e.weight) AS maxWeight;

CALL gds.graph.project(
  'userSimilarity',
  'User',
  { SIMILAR: { orientation: 'UNDIRECTED', properties: ['weight', 'cost'] } }
)
YIELD graphName, nodeCount, relationshipCount
RETURN graphName, nodeCount, relationshipCount;

CALL gds.louvain.write('userSimilarity', {
  relationshipWeightProperty: 'weight',
  concurrency: 1, writeProperty: 'communityId'
})
YIELD communityCount, modularity, ranLevels
RETURN communityCount, modularity, ranLevels;

MATCH (u:User)
WHERE COUNT { (u)-[:SIMILAR]-() } > 0
RETURN u.communityId AS communityId, count(*) AS size
ORDER BY size DESC
LIMIT 10;

MATCH (u:User)
WHERE COUNT { (u)-[:SIMILAR]-() } > 0
WITH u.communityId AS communityId, collect(u) AS members
ORDER BY size(members) DESC

UNWIND members AS u
MATCH (u)-[r:RATED]->(:Movie)-[:HAS_GENRE]->(g:Genre)
WHERE r.rating >= 4
WITH communityId, size(members) AS communitySize, g.name AS genre, count(*) AS highRatings
ORDER BY communityId, highRatings DESC, genre
WITH communityId, communitySize, collect(genre + ' (' + toString(highRatings) + ')')[..3] AS topGenres
RETURN communityId, communitySize, topGenres
ORDER BY communitySize DESC;

MATCH (u:User)-[r:RATED]->(:Movie)-[:HAS_GENRE]->(g:Genre)
WHERE r.rating >= 4 AND COUNT { (u)-[:SIMILAR]-() } > 0
WITH u.communityId AS communityId, g.name AS genre, count(*) AS n
WITH collect({communityId: communityId, genre: genre, n: n}) AS rows, sum(n) AS total
UNWIND rows AS row
WITH row, total,
     reduce(s = 0, x IN rows | s + CASE WHEN x.communityId = row.communityId THEN x.n ELSE 0 END) AS communityTotal,
     reduce(s = 0, x IN rows | s + CASE WHEN x.genre = row.genre THEN x.n ELSE 0 END) AS genreTotal
WITH row.communityId AS communityId, row.genre AS genre, communityTotal,
     round((1.0 * row.n / communityTotal) / (1.0 * genreTotal / total), 2) AS lift
WHERE communityTotal > 5000
WITH communityId, communityTotal, genre, lift
ORDER BY communityId, lift DESC
RETURN communityId, communityTotal AS highRatings,
       collect(genre + ' x' + toString(lift))[..3] AS overRepresentedGenres
ORDER BY highRatings DESC
LIMIT 10;

MATCH (u:User)
WITH u, COUNT { (u)-[:SIMILAR]-() } AS degree
WHERE degree > 0
RETURN u.userId AS userId, degree
ORDER BY degree, userId
LIMIT 10;

UNWIND [[3718,1524],[3403,1753],[4062,4277],[4277,5831]] AS pair
MATCH (source:User {userId: pair[0]}), (target:User {userId: pair[1]})
CALL gds.shortestPath.dijkstra.stream('userSimilarity', {
  sourceNode: source,
  targetNode: target,
  relationshipWeightProperty: 'cost'
})
YIELD totalCost, nodeIds
RETURN pair, size(nodeIds) - 1 AS hops,
       size(nodeIds) - 2 AS intermediateUsers,
       round(totalCost, 4) AS totalCost,
       [nodeId IN nodeIds | gds.util.asNode(nodeId).userId] AS userChain;

UNWIND [3718,3403,4277] AS uid
MATCH (source:User {userId:uid})
CALL gds.allShortestPaths.dijkstra.stream('userSimilarity', {
  sourceNode: source
})
YIELD nodeIds
WITH uid, size(nodeIds) - 1 AS hops
WHERE hops > 0
RETURN uid, count(*) AS reachableUsers,
       round(avg(hops), 2) AS avgHops,
       max(hops) AS maxHops;

MATCH (source:User {userId: 3718})
CALL gds.allShortestPaths.dijkstra.stream('userSimilarity', {
  sourceNode: source
})
YIELD nodeIds
WITH size(nodeIds) - 1 AS hops
WHERE hops > 0
RETURN hops, count(*) AS users
ORDER BY hops;

MATCH (u:User)-[s:SIMILAR]-(v:User)
WHERE u.userId=4277
RETURN u.userId AS center,v.userId AS neighbour,v.communityId AS community,s.weight AS weight
ORDER BY weight DESC,neighbour LIMIT 12;

MATCH (a:User)-[r:SIMILAR]->(b:User)
WITH CASE WHEN a.communityId < b.communityId THEN a.communityId ELSE b.communityId END AS leftId,
     CASE WHEN a.communityId < b.communityId THEN b.communityId ELSE a.communityId END AS rightId
RETURN leftId,rightId,count(*) AS links ORDER BY leftId,rightId;

CALL gds.graph.drop('userSimilarity') YIELD graphName RETURN graphName;

MATCH ()-[sim:SIMILAR]-() DELETE sim;

MATCH (u:User) REMOVE u.communityId;
