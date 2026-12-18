// queries/part3.cypher

// ------------------------------------------------------------------
// Query 1. Thriller movies with an average rating above 4.0
// ------------------------------------------------------------------
MATCH (:Genre {name: 'Thriller'})<-[:HAS_GENRE]-(m:Movie)<-[r:RATED]-(:User)
WITH m, avg(r.rating) AS avgRating, count(r) AS numRatings
WHERE avgRating > 4.0
RETURN m.title AS title, m.year AS year,
       round(avgRating, 2) AS avgRating, numRatings
ORDER BY avgRating DESC, numRatings DESC;

// ------------------------------------------------------------------
// Query 2. Users who gave a rating of 5 to more than 50 movies
// ------------------------------------------------------------------
MATCH (u:User)-[r:RATED]->(:Movie)
WHERE r.rating = 5
WITH u, count(r) AS fiveStarCount
WHERE fiveStarCount > 50
RETURN u.userId AS userId, u.gender AS gender, u.age AS age, fiveStarCount
ORDER BY fiveStarCount DESC, userId;

// ------------------------------------------------------------------
// Query 3. Movies that both users (1 and 2) rated highly (>= 4)
// ------------------------------------------------------------------
MATCH (u1:User {userId: 1})-[r1:RATED]->(m:Movie)<-[r2:RATED]-(u2:User {userId: 2})
WHERE r1.rating >= 4 AND r2.rating >= 4
RETURN m.title AS title, m.year AS year,
       r1.rating AS ratingUser1, r2.rating AS ratingUser2
ORDER BY r1.rating + r2.rating DESC, title;

// ------------------------------------------------------------------
// Query 4. Genres whose movies are consistently rated highly:
// average, spread and share of high ratings, plus the number of ratings
// ------------------------------------------------------------------
MATCH (g:Genre)<-[:HAS_GENRE]-(:Movie)<-[r:RATED]-(:User)
WITH g, avg(r.rating) AS avgRating, stDev(r.rating) AS spread, count(r) AS numRatings,
     sum(CASE WHEN r.rating >= 4 THEN 1 ELSE 0 END) AS highRatings
RETURN g.name AS genre,
       round(avgRating, 2) AS avgRating,
       round(spread, 2) AS stDev,
       round(100.0 * highRatings / numRatings, 1) AS highRatingsPct,
       numRatings
ORDER BY avgRating DESC;

// ------------------------------------------------------------------
// Query 5. Recommendation "users with similar taste also watched"
// for userId = 1 (user-based collaborative filtering):
//   1) neighbours = 50 users with the most movies that both rated >= 4;
//   2) candidates = movies the neighbours rated >= 4 and the target user has not rated;
//   3) rank by the number of neighbours who recommend the movie.
// ------------------------------------------------------------------
MATCH (me:User {userId: 1})-[r1:RATED]->(:Movie)<-[r2:RATED]-(other:User)
WHERE r1.rating >= 4 AND r2.rating >= 4 AND other <> me
WITH me, other, count(*) AS commonLiked
ORDER BY commonLiked DESC, other.userId
LIMIT 50
MATCH (other)-[r:RATED]->(rec:Movie)
WHERE r.rating >= 4 AND NOT EXISTS { (me)-[:RATED]->(rec) }
WITH rec, count(other) AS recommenders, avg(r.rating) AS avgRating
RETURN rec.title AS title, rec.year AS year,
       recommenders, round(avgRating, 2) AS avgNeighbourRating
ORDER BY recommenders DESC, avgRating DESC, title
LIMIT 10;

// ------------------------------------------------------------------
// Query 6. Shortest chain between two users through co-rated movies.
// Users 1 and 46 have no movie in common, so the path is longer than 2.
// ------------------------------------------------------------------
MATCH (u1:User {userId: 1}), (u2:User {userId: 46})
MATCH p = shortestPath((u1)-[:RATED*..10]-(u2))
RETURN length(p) AS pathLength,
       [n IN nodes(p) | CASE WHEN n:User THEN 'User ' + toString(n.userId) ELSE n.title END] AS chain;

// The same query for a pair with common movies (expected length: 2)
MATCH (u1:User {userId: 1}), (u2:User {userId: 2})
MATCH p = shortestPath((u1)-[:RATED*..10]-(u2))
RETURN length(p) AS pathLength,
       [n IN nodes(p) | CASE WHEN n:User THEN 'User ' + toString(n.userId) ELSE n.title END] AS chain;
