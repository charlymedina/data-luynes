-- Accès aux autres professionnels de santé (APL, DREES), dernier millésime : Luynes, Indre-et-Loire, France.
-- Unité : équivalents temps plein (ETP) accessibles pour 100 000 habitants standardisés.
-- Moyennes pondérées par la population standardisée ; rang 1 = accès le meilleur parmi les communes d'Indre-et-Loire.
-- Résultat : src/data/generated/apl_autres.json (une ligne par profession)
WITH france AS (
  SELECT profession, sum(apl * population_std) / sum(population_std) AS apl_france
  FROM apl_autres GROUP BY profession
),
dep AS (
  SELECT a.profession, sum(a.apl * a.population_std) / sum(a.population_std) AS apl_37, count(*) AS nb_communes
  FROM apl_autres a JOIN communes_37 c ON c.code = a.code
  GROUP BY a.profession
),
rangs AS (
  SELECT a.profession, a.code, a.apl, rank() OVER (PARTITION BY a.profession ORDER BY a.apl DESC) AS rang
  FROM apl_autres a JOIN communes_37 c ON c.code = a.code
)
SELECT
  r.profession,
  round(r.apl, 1)        AS apl,
  round(d.apl_37, 1)     AS apl_37,
  round(f.apl_france, 1) AS apl_france,
  r.rang::INTEGER        AS rang,
  d.nb_communes::INTEGER AS nb_communes
FROM rangs r JOIN dep d USING (profession) JOIN france f USING (profession)
WHERE r.code = '37139'
ORDER BY r.profession;
