-- Calendrier des restrictions d'eau à Luynes : pour chaque année, une chaîne de 214 caractères = les jours du
-- 1er avril au 31 octobre (période où se concentrent les restrictions de sécheresse), un chiffre par jour :
-- 0 aucune restriction, 1 vigilance, 2 alerte, 3 alerte renforcée, 4 crise.
-- 9 = jour non fiable (arrêté à la date de début erronée, voir _eau_restrictions.sql) : ni compté ni coloré comme restriction.
-- « hors_periode » = jours sous restriction hors de cette fenêtre (comptés dans les totaux, pas dans le calendrier).
-- Résultat : src/data/generated/eau_restrictions_calendrier.json (une ligne par année)
WITH jours AS (
  SELECT a.annee, make_date(a.annee, 4, 1) + d::INTEGER AS jour
  FROM annees_restrictions_eau a, range(0, 214) t(d)
)
SELECT
  j.annee,
  string_agg(coalesce(r.niveau, CASE WHEN dd.date IS NOT NULL THEN 9 ELSE 0 END)::VARCHAR, '' ORDER BY j.jour) AS jours,
  (SELECT count(*) FROM restrictions_eau x
   WHERE x.code = '37139' AND x.annee = j.annee AND (month(x.date) < 4 OR month(x.date) > 10))::INTEGER AS hors_periode
FROM jours j
LEFT JOIN restrictions_eau r ON r.code = '37139' AND r.date = j.jour
LEFT JOIN jours_douteux_eau dd ON dd.date = j.jour
GROUP BY j.annee
ORDER BY j.annee;
