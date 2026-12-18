// queries/part2_load.cypher

// ------------------------------------------------------------------
// 0. Uniqueness constraints. Each one is backed by an index, so they
//    speed up every MERGE / MATCH by key below and guarantee that a
//    repeated run cannot create duplicate nodes.
// ------------------------------------------------------------------
CREATE CONSTRAINT user_id IF NOT EXISTS FOR (u:User) REQUIRE u.userId IS UNIQUE;
CREATE CONSTRAINT movie_id IF NOT EXISTS FOR (m:Movie) REQUIRE m.movieId IS UNIQUE;
CREATE CONSTRAINT genre_name IF NOT EXISTS FOR (g:Genre) REQUIRE g.name IS UNIQUE;

// Secondary index for lookups and filters by release year
CREATE INDEX movie_year IF NOT EXISTS FOR (m:Movie) ON (m.year);
CREATE INDEX movie_title IF NOT EXISTS FOR (m:Movie) ON (m.title);

// Wait until all indexes are online before loading
CALL db.awaitIndexes(300);

// ------------------------------------------------------------------
// 1. Users
// ------------------------------------------------------------------
LOAD CSV WITH HEADERS FROM 'file:///users.csv' AS row
MERGE (u:User {userId: toInteger(row.userId)})
SET u.gender = row.gender,
    u.age = toInteger(row.age),
    u.occupation = toInteger(row.occupation);

// ------------------------------------------------------------------
// 2. Movies. Every title ends with the release year, "Toy Story (1995)":
//    the last 6 characters are split off into a separate numeric property.
// ------------------------------------------------------------------
LOAD CSV WITH HEADERS FROM 'file:///movies.csv' AS row
MERGE (m:Movie {movieId: toInteger(row.movieId)})
SET m.title = trim(left(row.title, size(row.title) - 6)),
    m.year = toInteger(substring(row.title, size(row.title) - 5, 4));

// ------------------------------------------------------------------
// 3. Genres and Movie -> Genre relationships ("Action|Comedy" -> 2 edges)
// ------------------------------------------------------------------
LOAD CSV WITH HEADERS FROM 'file:///movies.csv' AS row
MATCH (m:Movie {movieId: toInteger(row.movieId)})
UNWIND split(row.genres, '|') AS genreName
MERGE (g:Genre {name: genreName})
MERGE (m)-[:HAS_GENRE]->(g);

// ------------------------------------------------------------------
// 4. Ratings: ~1M relationships, loaded in batches of 10 000 rows,
//    each batch in its own transaction.
// ------------------------------------------------------------------
CALL apoc.periodic.iterate(
  "LOAD CSV WITH HEADERS FROM 'file:///ratings.csv' AS row RETURN row",
  "MATCH (u:User {userId: toInteger(row.userId)})
   MATCH (m:Movie {movieId: toInteger(row.movieId)})
   MERGE (u)-[r:RATED]->(m)
   SET r.rating = toInteger(row.rating),
       r.timestamp = toInteger(row.timestamp)",
  {batchSize: 10000, parallel: false}
)
YIELD batches, total, committedOperations, failedOperations, errorMessages
RETURN batches, total, committedOperations, failedOperations, errorMessages;

// ------------------------------------------------------------------
// 5. Checks
// ------------------------------------------------------------------
MATCH (u:User) RETURN count(u) AS users;
MATCH (m:Movie) RETURN count(m) AS movies;
MATCH (g:Genre) RETURN count(g) AS genres;
MATCH ()-[r:HAS_GENRE]->() RETURN count(r) AS movieGenreLinks;
MATCH ()-[r:RATED]->() RETURN count(r) AS ratings;

// No duplicates: every key occurs exactly once (expected: 0 rows)
MATCH (u:User) WITH u.userId AS id, count(*) AS c WHERE c > 1 RETURN 'User' AS label, id, c
UNION ALL
MATCH (m:Movie) WITH m.movieId AS id, count(*) AS c WHERE c > 1 RETURN 'Movie' AS label, id, c;

// No duplicate ratings: a user rates a movie at most once (expected: 0)
MATCH (u:User)-[r:RATED]->(m:Movie)
WITH u, m, count(r) AS c WHERE c > 1
RETURN count(*) AS duplicatedRatings;

MATCH (m:Movie)-[r:HAS_GENRE]->(g:Genre)
WITH m,g,count(r) AS c WHERE c > 1
RETURN count(*) AS duplicateGenres;

SHOW INDEXES YIELD name,state WHERE name IN ['user_id','movie_id','genre_name','movie_title','movie_year'] RETURN name,state ORDER BY name;
