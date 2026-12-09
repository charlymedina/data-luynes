-- Vues partagées « Accès aux soins » (APL, DREES) — fichier « _ » : exécuté en premier, ne produit pas de JSON.
--
-- L'APL (accessibilité potentielle localisée) mesure, pour chaque commune, l'offre de soins réellement accessible
-- aux habitants : médecins des communes voisines comptés selon le temps de trajet, activité de chaque professionnel,
-- besoins de la population selon l'âge. Pour les médecins : nombre de consultations accessibles par habitant et par an.
-- Pour les autres professions : équivalents temps plein (ETP) pour 100 000 habitants.
--
-- Les classeurs xlsx ont un onglet par millésime (« APL 2022 », « APL 2023 », « APL 2024 »…), des lignes de titre
-- (l'en-tête est à la ligne 9, les données commencent à la ligne 11) et toute la France.
-- NB : DuckDB ne sait pas lister les onglets : quand la DREES ajoute un millésime, ajouter une ligne ci-dessous.
INSTALL excel;
LOAD excel;

-- 1) Médecins généralistes : une ligne par commune et par millésime.
--    colonne A = code INSEE, C = APL, D = APL en ne comptant que les médecins de 65 ans ou moins,
--    G = population standardisée par l'âge (poids de chaque tranche d'âge selon sa consommation de soins), H = population.
CREATE OR REPLACE VIEW apl_medecins AS
SELECT annee, A AS code, C::DOUBLE AS apl, D::DOUBLE AS apl_65_ou_moins, G::DOUBLE AS population_std, H::DOUBLE AS population
FROM (
  SELECT 2022 AS annee, * FROM read_xlsx('data/raw/apl_medecins/apl.xlsx', sheet = 'APL 2022', header = false, range = 'A11:H40000', all_varchar = true)
  UNION ALL
  SELECT 2023, * FROM read_xlsx('data/raw/apl_medecins/apl.xlsx', sheet = 'APL 2023', header = false, range = 'A11:H40000', all_varchar = true)
  UNION ALL
  SELECT 2024, * FROM read_xlsx('data/raw/apl_medecins/apl.xlsx', sheet = 'APL 2024', header = false, range = 'A11:H40000', all_varchar = true)
)
WHERE A ~ '^[0-9AB]{5}$' AND try_cast(C AS DOUBLE) IS NOT NULL;

-- 2) Autres professions (dernier millésime seulement) : A = code, C = APL (ETP pour 100 000 habitants standardisés),
--    D = population standardisée.
CREATE OR REPLACE VIEW apl_autres AS
SELECT profession, A AS code, C::DOUBLE AS apl, D::DOUBLE AS population_std
FROM (
  SELECT 'infirmiers' AS profession, * FROM read_xlsx('data/raw/apl_infirmiers/apl.xlsx', sheet = 'APL 2024', header = false, range = 'A11:D40000', all_varchar = true)
  UNION ALL
  SELECT 'kines', * FROM read_xlsx('data/raw/apl_kines/apl.xlsx', sheet = 'APL 2024', header = false, range = 'A11:D40000', all_varchar = true)
  UNION ALL
  SELECT 'sages_femmes', * FROM read_xlsx('data/raw/apl_sages_femmes/apl.xlsx', sheet = 'APL 2024', header = false, range = 'A11:D40000', all_varchar = true)
  UNION ALL
  SELECT 'dentistes', * FROM read_xlsx('data/raw/apl_dentistes/apl.xlsx', sheet = 'APL 2024', header = false, range = 'A11:D40000', all_varchar = true)
)
WHERE A ~ '^[0-9AB]{5}$' AND try_cast(C AS DOUBLE) IS NOT NULL;
