/**
 * Accès aux soins : accessibilité potentielle localisée (APL) de la DREES, générée par `npm run data`
 * (voir data/sql/_apl.sql, apl_medecins.sql, apl_autres.sql).
 */
import medecinsRows from './generated/apl_medecins.json';
import autresRows from './generated/apl_autres.json';

/** Médecins généralistes : un millésime (APL en consultations accessibles par habitant et par an). */
export interface AplMedecins {
  annee: number;
  apl: number;
  apl_65_ou_moins: number;
  apl_37: number;
  apl_france: number;
  rang: number;
  nb_communes: number;
  communes_sous_seuil: number;
  /** Seuil officiel de « zone d'intervention prioritaire » (arrêté du 13 novembre 2017). */
  seuil: number;
}

export type ProfessionApl = 'infirmiers' | 'kines' | 'sages_femmes' | 'dentistes';

/** Autres professions, dernier millésime, en équivalents temps plein pour 100 000 habitants. */
export interface AplAutre {
  profession: ProfessionApl;
  apl: number;
  apl_37: number;
  apl_france: number;
  rang: number;
  nb_communes: number;
}

export const LIBELLES_PROFESSIONS: Record<ProfessionApl, string> = {
  infirmiers: 'Infirmiers',
  kines: 'Kinésithérapeutes',
  sages_femmes: 'Sages-femmes',
  dentistes: 'Chirurgiens-dentistes',
};

export const aplMedecinsAnnees: readonly AplMedecins[] = medecinsRows as AplMedecins[];
/** Dernier millésime (absent seulement si Luynes disparaissait du fichier). */
export const aplMedecins: AplMedecins | undefined = aplMedecinsAnnees.at(-1);
export const aplAutres: readonly AplAutre[] = autresRows as AplAutre[];
