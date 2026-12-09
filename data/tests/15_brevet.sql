-- Tests du brevet (collège de Luynes) : taux plausibles, une seule ligne par session, séries suivies. Zéro ligne = tout va bien.

SELECT 'brevet : taux de réussite hors de 0-100 (session ' || session || ')' AS probleme
FROM ecoles_brevet WHERE taux NOT BETWEEN 0 AND 100 OR taux_37 NOT BETWEEN 0 AND 100

UNION ALL
SELECT 'brevet : nombre de candidats implausible pour un collège (session ' || session || ' : ' || candidats || ')'
FROM ecoles_brevet WHERE candidats NOT BETWEEN 20 AND 400

UNION ALL
SELECT 'brevet : session en double (' || session || ')'
FROM ecoles_brevet GROUP BY session HAVING count(*) > 1

UNION ALL
SELECT 'brevet : moins de 10 sessions (jeu de données incomplet ?)'
WHERE (SELECT count(*) FROM ecoles_brevet) < 10

UNION ALL
SELECT 'brevet : la dernière session date de plus de 3 ans'
WHERE (SELECT max(session) FROM ecoles_brevet) < year(current_date) - 3;
