-- Tests des boîtes aux lettres de La Poste. Zéro ligne = tout va bien.

SELECT 'quotidien_poste : aucune boîte pour Luynes' AS probleme
WHERE (SELECT count(*) FROM quotidien_poste_boites) = 0

UNION ALL
-- si le serveur tronquait la réponse (plus de lignes que demandé), le total départemental serait faux
SELECT 'quotidien_poste : total départemental suspect (' || boites_37 || ')'
FROM quotidien_poste_resume WHERE boites_37 < 300 OR boites_37 >= 10000

UNION ALL
SELECT 'quotidien_poste : rang incohérent'
FROM quotidien_poste_resume WHERE rang < 1 OR rang > nb_communes OR nb_communes < 250 OR pour_1000 <= 0 OR pour_1000 > 20

UNION ALL
SELECT 'quotidien_poste : heure de levée invraisemblable (' || identifiant || ')'
FROM quotidien_poste_boites
WHERE (heure_semaine IS NOT NULL AND heure_semaine NOT BETWEEN '05:00' AND '21:00')
   OR (heure_samedi IS NOT NULL AND heure_samedi NOT BETWEEN '05:00' AND '21:00')

UNION ALL
SELECT 'quotidien_poste : la boîte ' || identifiant || ' est hors de Luynes'
FROM quotidien_poste_boites WHERE lat NOT BETWEEN 47.3 AND 47.5 OR lon NOT BETWEEN 0.45 AND 0.65

UNION ALL
SELECT 'quotidien_poste : levée du samedi après 20 h'
FROM quotidien_poste_resume WHERE levee_samedi_tardive > '20:00';
