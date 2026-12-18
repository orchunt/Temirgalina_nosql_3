-- movies(movie_id, title, year), ratings(user_id, movie_id, rating, ts)
WITH neighbours AS (
    SELECT b.user_id, COUNT(*) AS common_liked
    FROM ratings a
    JOIN ratings b ON b.movie_id = a.movie_id
    WHERE a.user_id = 1 AND b.user_id <> 1
      AND a.rating >= 4 AND b.rating >= 4
    GROUP BY b.user_id
    ORDER BY common_liked DESC, b.user_id
    LIMIT 50
)
SELECT m.title, m.year, COUNT(*) AS recommenders,
       ROUND(AVG(r.rating), 2) AS avg_neighbour_rating
FROM neighbours n
JOIN ratings r ON r.user_id = n.user_id
JOIN movies m ON m.movie_id = r.movie_id
WHERE r.rating >= 4
  AND NOT EXISTS (
      SELECT 1 FROM ratings seen
      WHERE seen.user_id = 1 AND seen.movie_id = m.movie_id
  )
GROUP BY m.movie_id, m.title, m.year
ORDER BY recommenders DESC, AVG(r.rating) DESC, m.title
LIMIT 10;
