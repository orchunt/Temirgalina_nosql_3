// queries/part4_supernodes.cypher

// ------------------------------------------------------------------
// Step 1. Top 20 nodes by degree across the whole graph.
// ------------------------------------------------------------------
MATCH (n)
WITH n, COUNT { (n)--() } AS degree
RETURN labels(n)[0] AS label,
       coalesce(n.title, n.name, toString(n.userId)) AS node,
       degree
ORDER BY degree DESC
LIMIT 20;

// ------------------------------------------------------------------
// Step 2. Degree distribution per label: what counts as "anomalous"
// ------------------------------------------------------------------
MATCH (n)
WITH labels(n)[0] AS label, COUNT { (n)--() } AS degree
RETURN label,
       count(*) AS nodes,
       round(avg(degree), 1) AS avgDegree,
       percentileCont(degree, 0.5) AS median,
       percentileCont(degree, 0.99) AS p99,
       max(degree) AS maxDegree
ORDER BY maxDegree DESC;

// ------------------------------------------------------------------
// Step 3. Genre nodes: direct degree and the number of ratings
// reachable in two hops (the real cost of traversing through a genre)
// ------------------------------------------------------------------
MATCH (g:Genre)
WITH g, COUNT { (g)<-[:HAS_GENRE]-() } AS movies
MATCH (g)<-[:HAS_GENRE]-(m:Movie)
WITH g, movies, m, COUNT { (m)<-[:RATED]-() } AS movieRatings
WITH g, movies, sum(movieRatings) AS ratingsTwoHops
RETURN g.name AS genre, movies, ratingsTwoHops
ORDER BY ratingsTwoHops DESC;

// ------------------------------------------------------------------
// Step 4. Effect on a query: the same pattern anchored at a supernode
// and at an ordinary movie. Compare "db hits" and time in the output.
// ------------------------------------------------------------------
PROFILE
MATCH (m:Movie {title: 'American Beauty'})<-[:RATED]-(u:User)-[r:RATED]->(other:Movie)
WHERE r.rating = 5
RETURN count(*) AS paths;

PROFILE
MATCH (m:Movie {title: 'Third Man, The'})<-[:RATED]-(u:User)-[r:RATED]->(other:Movie)
WHERE r.rating = 5
RETURN count(*) AS paths;
