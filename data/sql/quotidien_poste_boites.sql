-- Les boîtes aux lettres de rue de Luynes, avec leurs heures de levée, de la levée la plus tardive à la plus matinale.
-- Résultat : src/data/generated/quotidien_poste_boites.json (une ligne par boîte)
SELECT identifiant, adresse, heure_semaine, heure_samedi, lat, lon
FROM quotidien_boites
WHERE code = '37139'
ORDER BY heure_semaine DESC NULLS LAST, adresse;
