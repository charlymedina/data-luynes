-- Fiche d'identité de Luynes.
-- Population : dernière population légale de l'INSEE (vue communes_37 de _departement.sql),
-- la même que le dernier point de la série historique (population_faits) — vérifié par data/tests/01_luynes.sql.
-- Surface, codes postaux, département et région : API Géo.
-- Résultat : src/data/generated/commune.json (une ligne).
SELECT
  g.nom,
  g.code                                        AS code_insee,
  g.codesPostaux[1]                             AS code_postal,   -- les listes DuckDB commencent à 1
  c.population::INTEGER                         AS population,
  c.annee_population                            AS annee_population,
  round(g.surface / 100, 1)::DOUBLE             AS surface_km2,   -- l'API donne la surface en hectares
  round(c.population / (g.surface / 100))::INTEGER AS densite_hab_km2,
  g.departement.nom                             AS departement,
  g.region.nom                                  AS region
FROM read_json('data/raw/commune.json') g
JOIN communes_37 c ON c.code = g.code;
