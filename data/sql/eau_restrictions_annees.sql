-- Jours sous restriction d'eau (sécheresse, VigiEau) par année : Luynes, moyenne des communes d'Indre-et-Loire, rang.
-- « jours » = jours où au moins une restriction est en vigueur ; chaque jour est classé au niveau le plus strict
-- (1 vigilance, 2 alerte, 3 alerte renforcée, 4 crise). Une année sans restriction = 0 jour.
-- L'année en cours n'est pas terminée : « en_cours » = vrai, « derniere_date » = dernier jour publié.
-- Rang 1 = la commune qui a eu le plus de jours sous restriction (communes sans restriction : ex æquo).
-- Jours non fiables (voir _eau_restrictions.sql) : exclus des comptes ; une année qui en contient (fiable = faux)
-- n'a donc qu'un MINIMUM de jours (« au moins »), à ne pas présenter comme un total.
-- Résultat : src/data/generated/eau_restrictions_annees.json (une ligne par année)
WITH communes AS (
  SELECT a.annee, c.code
  FROM annees_restrictions_eau a CROSS JOIN communes_37 c
),
jours_commune AS (
  SELECT x.annee, x.code, count(r.date) AS jours
  FROM communes x
  LEFT JOIN restrictions_eau r ON r.code = x.code AND r.annee = x.annee
  GROUP BY ALL
),
classement AS (
  SELECT
    annee, code, jours,
    rank() OVER (PARTITION BY annee ORDER BY jours DESC)                   AS rang,
    avg(jours) OVER (PARTITION BY annee)                                   AS jours_37_moyenne,
    max(jours) OVER (PARTITION BY annee)                                   AS jours_37_max,
    count(*) FILTER (WHERE jours > 0) OVER (PARTITION BY annee)            AS communes_touchees,
    count(*) OVER (PARTITION BY annee)                                     AS nb_communes
  FROM jours_commune
),
luynes AS (
  SELECT
    annee,
    count(*) FILTER (WHERE niveau = 1) AS jours_vigilance,
    count(*) FILTER (WHERE niveau = 2) AS jours_alerte,
    count(*) FILTER (WHERE niveau = 3) AS jours_alerte_renforcee,
    count(*) FILTER (WHERE niveau = 4) AS jours_crise,
    min(date) AS premier_jour,
    max(date) AS dernier_jour
  FROM restrictions_eau WHERE code = '37139' GROUP BY annee
),
douteux AS (
  SELECT year(date)::INTEGER AS annee, count(*) AS jours_douteux, min(date) AS debut, max(date) AS fin
  FROM jours_douteux_eau GROUP BY ALL
)
SELECT
  c.annee,
  c.jours::INTEGER                                                    AS jours,
  coalesce(d.jours_douteux, 0)::INTEGER                               AS jours_douteux,
  coalesce(d.jours_douteux, 0) = 0                                    AS fiable,
  d.debut::VARCHAR                                                    AS douteux_debut,
  d.fin::VARCHAR                                                      AS douteux_fin,
  coalesce(l.jours_vigilance, 0)::INTEGER                             AS jours_vigilance,
  coalesce(l.jours_alerte, 0)::INTEGER                                AS jours_alerte,
  coalesce(l.jours_alerte_renforcee, 0)::INTEGER                      AS jours_alerte_renforcee,
  coalesce(l.jours_crise, 0)::INTEGER                                 AS jours_crise,
  l.premier_jour::VARCHAR                                             AS premier_jour,
  l.dernier_jour::VARCHAR                                             AS dernier_jour,
  round(c.jours_37_moyenne, 1)::DOUBLE                                AS jours_37_moyenne,
  c.jours_37_max::INTEGER                                             AS jours_37_max,
  c.communes_touchees::INTEGER                                        AS communes_touchees,
  c.nb_communes::INTEGER                                              AS nb_communes,
  c.rang::INTEGER                                                     AS rang,
  c.annee = (SELECT max(annee) FROM restrictions_eau)                 AS en_cours,
  (SELECT max(date)::VARCHAR FROM restrictions_eau)                   AS derniere_date
FROM classement c
LEFT JOIN luynes l USING (annee)
LEFT JOIN douteux d USING (annee)
WHERE c.code = '37139'
ORDER BY c.annee;
