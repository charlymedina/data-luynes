-- Vues partagées du thème « Vie quotidienne » (fichier « _ » : exécuté en premier, ne produit pas de JSON).
-- Sources : ARCEP (fibre), Géo'DAE (défibrillateurs), Registre de preuve de covoiturage, Tours Métropole (verre, textile, bancs).
-- Le code postal 37230 est partagé avec Fondettes : on filtre toujours sur le code INSEE.

-- 1) Fibre : une ligne par commune d'Indre-et-Loire et par trimestre publié.
--    « locaux » = locaux (logements, entreprises…) recensés par l'ARCEP ; « fibre » = ceux raccordables à la fibre jusqu'au domicile (FttH).
CREATE OR REPLACE VIEW quotidien_fibre AS
SELECT
  code_insee                AS code,
  date::DATE                AS date_fin,
  nbr::INTEGER              AS locaux,
  elig_ftth::INTEGER        AS fibre
FROM read_parquet('data/raw/quotidien_fibre_37.parquet')
WHERE nbr::INTEGER > 0;

-- 2) Défibrillateurs : un par ligne, sans les doublons signalés par la base ni ceux hors service ou absents.
CREATE OR REPLACE VIEW quotidien_dae AS
SELECT
  c_com_insee                              AS code,
  c_nom                                    AS nom,
  c_adr_voie                               AS voie,
  c_acc = 'Extérieur'                      AS exterieur,
  c_dispo_horaires = '24/7'                AS permanent,   -- « 24/7 » dans la base ; l'autre valeur courante est « Mo-Su off »
  c_dae_mobile = 't'                       AS mobile,
  c_lat_coor1::DOUBLE                      AS lat,
  c_long_coor1::DOUBLE                     AS lon
FROM (SELECT unnest(data, recursive := true) FROM read_json('data/raw/quotidien_dae_37.json'))
WHERE c_doublon IS DISTINCT FROM 't' AND c_etat_fonct = 'En fonctionnement';

-- 3) Covoiturage : trajets par commune de départ et par an (une commune sans trajet enregistré est absente du fichier).
CREATE OR REPLACE VIEW quotidien_covoiturage AS
SELECT geocode_commune AS code, annee::INTEGER AS annee, valeur::DOUBLE::INTEGER AS trajets
FROM read_parquet('data/raw/quotidien_covoiturage_37.parquet');

-- 4) Points d'apport volontaire du verre de Tours Métropole (toute la métropole, pour comparer).
CREATE OR REPLACE VIEW quotidien_verre AS
SELECT city_insee_code AS code, geo_coordinates.lat::DOUBLE AS lat, geo_coordinates.lon::DOUBLE AS lon, geographic_address AS adresse
FROM read_json('data/raw/quotidien_verre_metropole.json');

-- La Poste : boîtes aux lettres de rue d'Indre-et-Loire (une par ligne), avec l'heure limite de dépôt en semaine et le samedi.
-- Les heures sont écrites « T09:00:00+00:00 » dans la source : c'est l'heure affichée sur la boîte (pas un décalage horaire),
-- on garde « 09:00 ». Une boîte sans heure renseignée reste NULL. Le numéro de voie « NULL » de la source devient vide.
CREATE OR REPLACE VIEW quotidien_boites AS
SELECT
  r.co_insee_com                                                   AS code,
  r.co_mup                                                         AS identifiant,
  trim(coalesce(nullif(r.va_no_voie, 'NULL'), '') || ' ' || coalesce(r.lb_voie_ext, '')) AS adresse,
  nullif(substr(r.hdl_semaine_extra, 2, 5), '')                    AS heure_semaine,
  nullif(substr(r.hdl_samedi_extra, 2, 5), '')                     AS heure_samedi,
  r.va_coord_adr_y::DOUBLE                                         AS lat,
  r.va_coord_adr_x::DOUBLE                                         AS lon
FROM (SELECT unnest(results) AS r FROM read_json('data/raw/quotidien_boites_37.json'));

-- La Poste : bureaux de poste, agences postales et points partenaires de Luynes.
CREATE OR REPLACE VIEW quotidien_poste AS
SELECT
  r.libelle_du_site                    AS nom,
  r.caracteristique_du_site            AS nature,
  r.adresse                            AS adresse,
  r.latitude::DOUBLE                   AS lat,
  r.longitude::DOUBLE                  AS lon
FROM (SELECT unnest(results) AS r FROM read_json('data/raw/quotidien_poste_luynes.json'));
