-- Accès aux médecins généralistes (APL, DREES) : Luynes, Indre-et-Loire et France, pour chaque millésime.
-- « apl » = consultations (ou visites, téléconsultations) de médecine générale accessibles par habitant et par an,
-- compte tenu de l'âge de la population. Seuil officiel de « zone d'intervention prioritaire » : APL < 2,5
-- (arrêté du 13 novembre 2017).
-- Moyennes d'un territoire = APL des communes pondéré par la population standardisée (consigne de la DREES).
-- Rang 1 = la commune où l'accès est le meilleur, parmi les communes d'Indre-et-Loire.
-- Résultat : src/data/generated/apl_medecins.json (une ligne par millésime)
WITH france AS (
  SELECT annee, sum(apl * population_std) / sum(population_std) AS apl_france, count(*) AS nb_communes_france
  FROM apl_medecins GROUP BY annee
),
dep AS (
  SELECT m.annee, sum(m.apl * m.population_std) / sum(m.population_std) AS apl_37, count(*) AS nb_communes,
         count(*) FILTER (WHERE m.apl < 2.5) AS communes_sous_seuil
  FROM apl_medecins m JOIN communes_37 c ON c.code = m.code
  GROUP BY m.annee
),
rangs AS (
  SELECT m.annee, m.code, m.apl, m.apl_65_ou_moins, m.population,
         rank() OVER (PARTITION BY m.annee ORDER BY m.apl DESC) AS rang
  FROM apl_medecins m JOIN communes_37 c ON c.code = m.code
)
SELECT
  r.annee,
  round(r.apl, 2)             AS apl,
  round(r.apl_65_ou_moins, 2) AS apl_65_ou_moins,
  round(d.apl_37, 2)          AS apl_37,
  round(f.apl_france, 2)      AS apl_france,
  r.rang::INTEGER                AS rang,
  d.nb_communes::INTEGER         AS nb_communes,
  d.communes_sous_seuil::INTEGER AS communes_sous_seuil,
  2.5::DOUBLE                 AS seuil
FROM rangs r
JOIN dep d USING (annee)
JOIN france f USING (annee)
WHERE r.code = '37139'
ORDER BY r.annee;
