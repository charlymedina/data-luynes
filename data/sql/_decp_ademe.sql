-- Vues partagées pour les marchés publics des AUTRES acheteurs que la mairie (DECP consolidées et enrichies, Koumoul).
-- Sources : data/raw/decp_ademe_luynes/ (marchés citant « Luynes », recherche texte faite par le serveur)
--           et data/raw/decp_ademe_titulaires/ (marchés dont le titulaire est domicilié à Luynes, code INSEE 37139).
-- Résultats : budget_chantiers.sql (chantiers à Luynes) et budget_entreprises_luynoises.sql (entreprises luynoises).
--
-- ⚠️ Les montants sont des PLAFONDS de contrat (maximum possible), jamais des dépenses : ils ne sont jamais additionnés.
-- ⚠️ Il existe une autre « Luynes » (Aix-en-Provence, Bouches-du-Rhône) : les filtres de budget_chantiers.sql l'écartent.

-- ─── Nettoyage d'un intitulé de marché ───
-- 1. retire les balises HTML (<br />) et décode quelques entités (&#8217; = apostrophe) ;
-- 2. replace les espaces multiples ; pour les intitulés « codés » de Tours Métropole (segments séparés par « | »),
--    garde chaque segment une seule fois, sans les numéros ni les sigles de service ;
-- 3. si tout est en majuscules, passe en minuscules avec une majuscule au début (et aux noms propres / sigles courants).
CREATE OR REPLACE MACRO objet_lisible(objet) AS (
  WITH
    -- Quelques intitulés de Tours Métropole arrivent avec des accents abîmés (« Am�nagement ») : on répare les mots connus.
    repare AS (
      SELECT list_reduce(
        ['Am�nagement>Aménagement', 'pr�liminaires>préliminaires', 'r�glementaires>réglementaires', 'r�gulier>régulier',
         '�puration>épuration', 'b�timents>bâtiments', 'activit�s>activités', 'M�tropole>Métropole',
         'Jou�-L�s>Joué-Lès', 'Mir�>Miré', 'Savonni�res>Savonnières', 'Par�ay>Parçay', 'L�s>Lès'],
        (acc, paire) -> replace(acc, split_part(paire, '>', 1), split_part(paire, '>', 2)),
        objet) AS t
    ),
    sans_html AS (
      SELECT trim(regexp_replace(
        regexp_replace(
          replace(replace(replace(replace(replace(replace(t, '&#8217;', '’'), '&#8211;', '–'), '&#039;', '’'), '&amp;', '&'), '&quot;', '"'), '&nbsp;', ' '),
          '<br\s*/?>', ' · ', 'gi'),
        '<[^>]+>', '', 'g')) AS t
      FROM repare
    ),
    espaces AS (
      SELECT trim(regexp_replace(t, '\s+', ' ', 'g')) AS t FROM sans_html
    ),
    segments AS (
      SELECT CASE
        WHEN t LIKE '%|%' THEN array_to_string(
          list_filter(
            list_transform(string_split(t, '|'), (s) -> trim(regexp_replace(trim(s), '^\d+\s*-\s*', ''))),
            (s, i) -> s <> '' AND NOT regexp_matches(s, '^(\d+|TMVL|TOURS_?)$')
                      AND list_position(list_transform(string_split(t, '|'), (z) -> trim(regexp_replace(trim(z), '^\d+\s*-\s*', ''))), s) = i),
          ' · ')
        ELSE t END AS t
      FROM espaces
    ),
    casse AS (
      SELECT CASE
        -- Tout en majuscules : minuscules, majuscule au début de la phrase, puis aux noms propres et sigles de la liste
        -- (un mot est reconnu quand il suit un espace, un tiret, une parenthèse, une barre oblique ou une apostrophe).
        WHEN t = upper(t) AND regexp_matches(t, '[A-Z]') THEN
          upper(left(trim(codes_en_majuscules), 1)) || substr(trim(codes_en_majuscules), 2)
        ELSE t END AS t
      FROM (
        SELECT
          t,
          list_reduce(
            ['luynes', 'fondettes', 'tours', 'chigny', 'mettray', 'chanceaux', 'joué', 'ballan', 'miré', 'savonnières', 'druye', 'villandry',
             'berthenay', 'parçay', 'loire', 'touraine', 'zi', 'dsp', 'amo', 'moe', 'sps', 'rd', 'tmvl', 'uhr', 'upad', 'ite'],
            (acc, mot) -> list_reduce(
              [' ', '-', '(', '/', '’', '''', '0', '1', '2', '3', '4', '5', '6', '7', '8', '9'],
              (a2, p) -> replace(a2, p || mot, p || CASE WHEN length(mot) <= 3 OR mot IN ('tmvl', 'upad') THEN upper(mot) ELSE upper(left(mot, 1)) || substr(mot, 2) END),
              acc),
            ' ' || lower(t)) AS r,
          -- les codes mêlant lettres et chiffres (« ms30 », « ac2001a1 ») restent en majuscules
          replace(array_to_string(list_transform(string_split(replace(r, '’', '’ '), ' '), (w) -> CASE WHEN regexp_matches(w, '\d') AND regexp_matches(w, '[a-z]') THEN upper(w) ELSE w END), ' '), '’ ', '’') AS codes_en_majuscules
        FROM segments
      )
    )
  SELECT CASE WHEN length(trim(t)) > 220 THEN left(trim(t), 217) || '…' ELSE trim(t) END FROM casse
);

-- Nom de l'acheteur sans les compléments entre parenthèses : « Commune de Luynes (Mairie) » → « Commune de Luynes ».
CREATE OR REPLACE MACRO acheteur_lisible(nom) AS trim(regexp_replace(nom, '\s*\(.*$', ''));

-- Nom d'un titulaire sans complément entre parenthèses (« Les Elfes (Compte Entreprise C.A.T. les Elfes) » → « Les Elfes »).
CREATE OR REPLACE MACRO titulaire_lisible(nom) AS trim(regexp_replace(nom, '\s*\(.*$', ''));

-- Vie privée : un titulaire qui ressemble à une PERSONNE PHYSIQUE (entrepreneur individuel) n'est jamais affiché.
-- Le jeu de données ne dit pas si un titulaire est une personne morale. On repère donc :
--   1. un nom entier de la forme « Prénom Nom » (2 ou 3 mots à majuscule initiale) dont un mot est un prénom courant ;
--   2. un « Prénom Nom » entre parenthèses (« SAS SV (Vincent Sicault) »).
-- Les mots d'entreprise (architectes, concept, exploitation…) évitent d'exclure à tort « Plop Architectes » ou « (Synerglace Exploitation) ».
-- En cas de doute on exclut : mieux vaut oublier une entreprise que nommer un particulier.
CREATE OR REPLACE MACRO prenoms_courants() AS ['alain', 'alexandre', 'alexis', 'alice', 'amandine', 'andre', 'anne', 'annie', 'antoine', 'arnaud', 'aurelie', 'axel', 'barbara', 'benoit', 'bernard', 'brigitte', 'bruno', 'camille', 'carine', 'catherine', 'cecile', 'cedric', 'celine', 'chantal', 'charles', 'charlotte', 'christian', 'christine', 'christophe', 'claire', 'claude', 'clement', 'corinne', 'cyril', 'damien', 'daniel', 'david', 'delphine', 'denis', 'didier', 'dominique', 'dorian', 'edouard', 'elisabeth', 'emilie', 'emmanuel', 'eric', 'etienne', 'eve', 'fabien', 'fabrice', 'florence', 'florent', 'francois', 'francoise', 'frederic', 'gabriel', 'gael', 'gerard', 'gilbert', 'gilles', 'guillaume', 'guy', 'helene', 'henri', 'herve', 'hugo', 'isabelle', 'jacques', 'jean', 'jeremy', 'jerome', 'joel', 'jonathan', 'joseph', 'jules', 'julie', 'julien', 'karine', 'laetitia', 'laurence', 'laurent', 'lea', 'leo', 'lionel', 'loic', 'louis', 'luc', 'lucas', 'lucie', 'ludovic', 'magali', 'manon', 'marc', 'marcel', 'margaux', 'marie', 'marine', 'marion', 'martine', 'mathieu', 'mathilde', 'maurice', 'maxime', 'michel', 'michele', 'mickael', 'morgane', 'nadine', 'nathalie', 'nicolas', 'noel', 'olivier', 'pascal', 'pascale', 'patrice', 'patrick', 'paul', 'philippe', 'pierre', 'quentin', 'rachel', 'raphael', 'raymond', 'regis', 'remi', 'rene', 'richard', 'robert', 'roger', 'romain', 'ronan', 'sabrina', 'samuel', 'sandrine', 'sebastien', 'serge', 'severine', 'simon', 'sophie', 'stephane', 'stephanie', 'sylvain', 'sylvie', 'thibault', 'thierry', 'thomas', 'valerie', 'vanessa', 'vincent', 'virginie', 'xavier', 'yann', 'yannick', 'yves', 'yvonne'];

CREATE OR REPLACE MACRO contient_prenom(texte) AS
  list_has_any(string_split(regexp_replace(lower(strip_accents(texte)), '[^a-z ]', ' ', 'g'), ' '), prenoms_courants());

CREATE OR REPLACE MACRO est_personne_physique(nom) AS (
  coalesce(
    regexp_matches(trim(regexp_replace(nom, '\s*\(.*$', '')), '^\p{Lu}[\p{Ll}\-'']+( \p{Lu}[\p{Ll}\-'']+){1,2}$')
      AND contient_prenom(regexp_replace(nom, '\s*\(.*$', ''))
      AND NOT regexp_matches(lower(nom), '(architect|ingénier|ingenier|concept|conseil|études|etudes|bureau|groupe|société|societe|entreprise|exploitation|compte|services?|travaux|bâtiment|batiment|électri|electri|plomb|menuiser|peinture|maçon|macon|paysag|espaces|fluides|technolog|logement|habitat|transports?|voyages|energie|énergie|association|cat |esat)'),
    false)
  OR coalesce(
    regexp_matches(nom, '\(\p{Lu}[\p{Ll}\-'']+( \p{Lu}[\p{Ll}\-'']+){1,2}\)')
      AND contient_prenom(regexp_extract(nom, '\(([^)]*)\)', 1))
      AND NOT regexp_matches(lower(regexp_extract(nom, '\(([^)]*)\)', 1)), '(exploitation|compte|entreprise|société|societe|groupe|services?|habitat|logement|c\.a\.t|esat|association)'),
    false)
);

-- ─── Lecture des deux fichiers, sans doublon exact ───
CREATE OR REPLACE VIEW decp_ademe_brut AS
SELECT DISTINCT *
FROM read_csv(
  ['data/raw/decp_ademe_luynes/*.csv', 'data/raw/decp_ademe_titulaires/*.csv'],
  header = true, all_varchar = true, union_by_name = true
);

-- ─── Dernière version de chaque marché ───
-- Un marché (« uid » = acheteur + identifiant + CPV) occupe plusieurs lignes : une par titulaire d'un groupement et une par
-- modification (avenant, bon de commande…, « modification_id » croissant). On garde la dernière modification de chaque marché ;
-- toutes ses lignes (= tous les titulaires du groupement) restent.
-- date_initiale = date de notification la plus ancienne du marché (les dates antérieures à 2000 sont des erreurs de saisie : ignorées).
CREATE OR REPLACE VIEW decp_ademe AS
WITH lignes AS (
  SELECT
    uid,
    id,
    acheteur_id,
    acheteur_nom,
    acheteur_departement_code,
    titulaire_id,
    titulaire_nom,
    titulaire_commune_code,
    objet,
    lieuExecution_code,
    try_cast(modification_id AS INTEGER)                                              AS modification,
    try_cast(montant AS DOUBLE)                                                       AS montant,
    montant_anomalie,
    CASE WHEN try_cast(dateNotification AS DATE) >= DATE '2000-01-01' THEN try_cast(dateNotification AS DATE) END AS date_notification
  FROM decp_ademe_brut
)
SELECT
  *,
  min(date_notification) OVER (PARTITION BY uid) AS date_initiale
FROM lignes
QUALIFY modification = max(modification) OVER (PARTITION BY uid);
