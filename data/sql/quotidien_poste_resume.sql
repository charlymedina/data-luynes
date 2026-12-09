-- Boîtes aux lettres de rue de Luynes (La Poste) : nombre, pour 1 000 habitants, comparaison avec l'Indre-et-Loire,
-- rang et horaires de levée. Heure de levée = heure limite de dépôt affichée sur la boîte.
-- Rang 1 = le plus de boîtes pour 1 000 habitants ; une commune sans boîte compte pour 0.
-- Résultat : src/data/generated/quotidien_poste_resume.json (une ligne)
WITH par_commune AS (
  SELECT c.code, c.population, count(b.identifiant) AS boites
  FROM communes_37 c LEFT JOIN quotidien_boites b ON b.code = c.code
  GROUP BY c.code, c.population
),
classement AS (
  SELECT
    code, boites,
    1000.0 * boites / population                                   AS pour_1000,
    rank() OVER (ORDER BY 1000.0 * boites / population DESC)      AS rang,
    count(*) OVER ()                                               AS nb_communes,
    count(*) FILTER (WHERE boites = 0) OVER ()                     AS communes_sans
  FROM par_commune
),
horaires AS (
  SELECT
    min(heure_semaine) AS levee_semaine_matinale,
    max(heure_semaine) AS levee_semaine_tardive,
    min(heure_samedi)  AS levee_samedi_matinale,
    max(heure_samedi)  AS levee_samedi_tardive,
    count(*) FILTER (WHERE heure_semaine IS NULL) AS sans_horaire
  FROM quotidien_boites WHERE code = '37139'
)
SELECT
  c.boites::INTEGER                                                   AS boites,
  round(c.pour_1000, 2)::DOUBLE                                       AS pour_1000,
  round(1000.0 * (SELECT count(*) FROM quotidien_boites) / (SELECT sum(population) FROM communes_37), 2)::DOUBLE AS pour_1000_37,
  (SELECT count(*) FROM quotidien_boites)::INTEGER                    AS boites_37,
  c.rang::INTEGER                                                     AS rang,
  c.nb_communes::INTEGER                                              AS nb_communes,
  c.communes_sans::INTEGER                                            AS communes_sans,
  h.levee_semaine_matinale, h.levee_semaine_tardive,
  h.levee_samedi_matinale, h.levee_samedi_tardive,
  h.sans_horaire::INTEGER                                             AS sans_horaire,
  (SELECT count(*) FROM quotidien_poste)::INTEGER                     AS points_poste,
  (SELECT count(*) FROM quotidien_poste WHERE nature ILIKE 'bureau%')::INTEGER AS bureaux
FROM classement c, horaires h
WHERE c.code = '37139';
