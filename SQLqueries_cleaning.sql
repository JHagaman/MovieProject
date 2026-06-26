
-- Get overall idea of everything in dataset
SELECT *
FROM tmdb
;

-- See how many movies are included
SELECT Count(*) AS total_rows
FROM tmdb
;

-- Check for duplicate entries
SELECT title, COUNT(*) AS occurance_count
FROM tmdb
GROUP BY title
HAVING COUNT(*) > 1
;

-- Found that there are many movies that have same titles but are different movies. So checked by their id.
SELECT id, COUNT(*) AS occurance_count
FROM tmdb
GROUP BY id
HAVING COUNT(*) > 1
;

-- Check for Nulls
SELECT COUNT(*) AS total,
	SUM(CASE WHEN budget IS NULL OR budget = 0 THEN 1 ELSE 0 END) AS budget_wrong,
    SUM(CASE WHEN revenue IS NULL OR revenue = 0  THEN 1 ELSE 0 END) AS revenue_wrong,
    SUM(CASE WHEN genres IS NULL OR genres = 0 THEN 1 ELSE 0 END) AS genre_wrong,
    SUM(CASE WHEN vote_count IS NULL OR vote_count < 0 THEN 1 ELSE 0 END) AS vote_wrong,
    SUM(CASE WHEN release_date IS NULL THEN 1 ELSE 0 END) AS date_wrong
FROM tmdb
;

-- Look for things to filter out. 
SELECT title, budget
FROM tmdb
WHERE budget IS NULL OR budget <1000
ORDER BY budget desc
;

-- Other filters
SELECT title, vote_count
FROM tmdb
WHERE vote_count IS NULL OR vote_count <100
ORDER BY vote_count desc
;


-- Add a clearer column for the Revenue and Budget per Million so it's more readable
SELECT genres, ROUND((revenue * 1.0)/1000000, 2)  AS revenue_million, ROUND((budget * 1.0)/1000000, 2) AS budget_million
FROM tmdb
GROUP BY genres, revenue_million, budget_million
ORDER BY revenue_million desc
;

-- List only the first genre in the column

SELECT TRIM(SUBSTRING_INDEX(genres, ',', 1)) AS Genre, ROUND((revenue * 1.0)/1000000, 2)  AS revenue_million
FROM tmdb
GROUP BY genre, revenue_million
ORDER BY revenue_million desc
;

-- Filter out info to make table: tmdb_cleaned

CREATE TABLE tmdb_cleaned AS
SELECT title, 
		TRIM(SUBSTRING_INDEX(genres, ',', 1)) AS Genre, 
		ROUND((revenue * 1.0)/1000000, 2)  AS revenue_million,
        ROUND((budget * 1.0)/1000000, 2) AS budget_million,
        release_date,
        RIGHT(release_date, 4) AS release_year,
        vote_average, 
        vote_count
FROM tmdb
;

-- Check new table

SELECT *
FROM tmdb_cleaned
;

-- Delete movies with no budget listed

SELECT COUNT(budget_million)
FROM tmdb_cleaned
WHERE budget_million = 0
;

DELETE FROM tmdb_cleaned
WHERE budget_million = 0
;

DELETE FROM tmdb_cleaned
WHERE revenue_million = 0
;

-- More checks

SELECT Count(Genre)
FROM tmdb_cleaned
WHERE Genre IS NULL OR Genre = ' '
;

SELECT COUNT(vote_count)
FROM tmdb_cleaned
WHERE vote_count < 10
;

DELETE FROM tmdb_cleaned
WHERE vote_count < 10
;

-- Check range of years
SELECT MIN(release_year), MAX(release_year)
FROM tmdb_cleaned
;

SELECT COUNT(release_year)
FROM tmdb_cleaned
WHERE release_year IS NULL OR release_year = 0
;

-- Look at average values to see if everything looks correct
SELECT COUNT(*) AS total_films,
	MIN(release_year) as min_release,
    MAX(release_year) as max_release,
    AVG(budget_million) as avg_budget,
    AVG(revenue_million) as avg_revenue,
    AVG(vote_average) as avg_rating
FROM tmdb_cleaned
;

-- The average budget looks a little low, so just going to investigate and see how many cheap movies there are. Might have to filter average budget higher

WITH budget_check AS
(
SELECT budget_million, 
	CASE WHEN budget_million >= 100 THEN 'BIG_BUDGET'
    WHEN budget_million BETWEEN 1 AND 99 THEN 'MID_BUDGET'
    ELSE 'MICRO_BUDGET'
	END AS budget_tier
FROM tmdb_cleaned
)
SELECT budget_tier, COUNT(budget_tier)
FROM budget_check
GROUP BY budget_tier
;

-- This gives an amount of movies that looks correct, so keeping data as is.


-- Now that we have the clean table, there are a number of columns to add.

SELECT *
FROM tmdb_cleaned
ORDER BY vote_average desc
;

-- Calculate a Return on Investment. This will show how much profit the movies make.

SELECT title,
	revenue_million - budget_million AS net_profit,
	ROUND((revenue_million - budget_million)/budget_million * 100, 2) AS roi_pct
FROM tmdb_cleaned
ORDER BY net_profit asc
;

SELECT *
FROM tmdb_cleaned
WHERE title = 'The Gray Man'
;

-- It appears that there are some streaming movies that don't have a box office revenue because they never went to theaters. Could filter those out by deleting the production companies that are streamers but it looks like a small enough amount of movies to leave in. There is some box office data for entries.

-- Going to create a new table with new columns to better help answer the business question of what kind of movie makes the most money

-- Budget Tiers

SELECT *,
	CASE
	WHEN budget_million >= 100 THEN 'BIG'
    WHEN budget_million BETWEEN 50 AND 99 THEN 'MID'
    WHEN budget_million BETWEEN 1 AND 49 THEN 'LOW'
    ELSE 'MICRO'
	END AS budget_tier
FROM tmdb_cleaned
;

-- Review Scores

SELECT *,
	CASE
    WHEN vote_average > 8 THEN 'Great'
    WHEN vote_average > 7 THEN 'Good'
    WHEN vote_average > 5 THEN 'Mixed'
    ELSE 'Bad'
    END AS review_scores
FROM tmdb_cleaned
;

-- Column for Decade Released

SELECT release_year,
	CONCAT(LEFT(release_year, 3), '0s') AS decade_released
FROM tmdb_cleaned
;

-- Add new columns to cleaned table for a finished table for further analysis and visualization

CREATE TABLE tmdb_analysis AS
SELECT title,
	Genre,
    revenue_million,
    budget_million,
    release_date,
    release_year,
    vote_average,
    vote_count,
    revenue_million - budget_million AS net_profit,
	ROUND((revenue_million - budget_million)/budget_million * 100, 2) AS roi_pct,
    CASE
	WHEN budget_million >= 100 THEN 'BIG'
    WHEN budget_million BETWEEN 50 AND 99 THEN 'MID'
    WHEN budget_million BETWEEN 1 AND 49 THEN 'LOW'
    ELSE 'MICRO'
	END AS budget_tier,
    CASE
    WHEN vote_average > 8 THEN 'Great'
    WHEN vote_average > 7 THEN 'Good'
    WHEN vote_average > 5 THEN 'Mixed'
    ELSE 'Bad'
    END AS review_scores,
    CONCAT(LEFT(release_year, 3), '0s') AS decade_released,
    SUBSTRING_INDEX(release_date, '/', 1) AS month_released
FROM tmdb_cleaned
;

-- Analysis/Exploration of data

SELECT *
FROM tmdb_analysis
;

-- Seeing what the average ROI is by Decade.

SELECT ROUND(AVG(roi_pct), 2) AS avg_ROI, decade_released
FROM tmdb_analysis
GROUP BY decade_released
ORDER BY AVG(roi_pct) desc
;

-- Average ROI by genre

SELECT genre, ROUND(AVG(roi_pct), 2) AS avg_ROI
FROM tmdb_analysis
GROUP BY genre
ORDER BY AVG(roi_pct) desc
;

-- Average ROI by Review score

SELECT review_scores, ROUND(AVG(roi_pct), 2) AS avg_ROI
FROM tmdb_analysis
GROUP BY review_scores
ORDER BY avg_ROI
;

SELECT * 
FROM tmdb_analysis
;

-- Answering the core question: What genre, buget, and review score is the best ROI?

SELECT Genre, budget_tier, review_scores,
	ROUND(AVG(roi_pct), 1) AS avg_roi_pct,
    ROUND(AVG(net_profit), 1) AS avg_net_profit,
    ROUND(AVG(vote_average), 1) AS avg_vote_score,
    Count(*)
FROM tmdb_analysis
GROUP BY genre, budget_tier, review_scores
ORDER BY avg_roi_pct desc
;

-- Looking to verify the top category, which is Micro budget horro that is mixed reviewed. Most of the super big horror earners do have mixed reviews.

SELECT title, genre, budget_tier, review_scores
FROM tmdb_analysis
WHERE genre = 'Horror'
	AND budget_tier = 'MICRO'
    AND review_scores = 'Mixed'
;

-- Which genres perform well the most?

SELECT genre,
	COUNT(*) AS total_films,
	ROUND(AVG(roi_pct), 1) AS avg_roi_pct,
    ROUND(AVG(net_profit), 1) AS avg_net_profit,
    SUM(CASE WHEN net_profit > 0 THEN 1 ELSE 0 END) As profitable_film,
    SUM(CASE WHEN net_profit > 0 THEN 1 ELSE 0 END) / COUNT(*) * 100 AS profit_rate_pct
FROM tmdb_analysis
GROUP BY genre
ORDER BY avg_roi_pct desc
;

-- Does bigger budget actually help?

SELECT budget_tier,
	COUNT(*) AS total_films,
	ROUND(AVG(roi_pct), 1) AS avg_roi_pct,
    ROUND(AVG(net_profit), 1) AS avg_net_profit,
    SUM(CASE WHEN net_profit > 0 THEN 1 ELSE 0 END) As profitable_film,
    (SUM(CASE WHEN net_profit > 0 THEN 1 ELSE 0 END) / COUNT(*) * 100) AS profit_rate_pct
FROM tmdb_analysis
GROUP BY budget_tier
;

-- Does the quality of movie matter?

SELECT review_scores, 
	budget_tier,
	ROUND(AVG(roi_pct), 1) AS avg_roi_pct,
    ROUND(AVG(net_profit), 1) AS avg_net_profit
FROM tmdb_analysis
GROUP BY review_scores, budget_tier
ORDER BY avg_roi_pct desc
;

-- What were the most successful movie decades, grouped by their genres?

SELECT decade_released, 
	genre, 
    ROUND(AVG(roi_pct), 1) AS avg_roi_pct,
    ROUND(AVG(net_profit), 1) AS avg_net_profit
FROM tmdb_analysis
GROUP BY decade_released, genre
HAVING COUNT(*) >= 10
ORDER BY avg_roi_pct desc, avg_net_profit 
;

-- Risk vs. Reward

SELECT genre,
	budget_tier,
    COUNT(*),
    ROUND(AVG(roi_pct), 1) AS avg_roi_pct,
    ROUND(STDDEV(roi_pct), 1) AS roi_stddev,
    ROUND(MIN(roi_pct), 1) as min_roi,
    ROUND(MAX(roi_pct), 1) as max_roi
FROM tmdb_analysis
GROUP BY genre, budget_tier
ORDER BY avg_roi_pct desc
;



;

