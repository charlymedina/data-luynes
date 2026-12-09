/**
 * Données « Eau potable », générées par `npm run data` (voir data/sql/_eau.sql et eau_*.sql).
 * Source : contrôle sanitaire de l'eau du robinet (ARS), API Hub'eau « qualité de l'eau potable ».
 */
import resumeRows from './generated/eau_resume.json';
import anneesRows from './generated/eau_annees.json';
import pompageResumeRows from './generated/eau_pompage_resume.json';
import pompageAnneesRows from './generated/eau_pompage_annees.json';
import pompageOuvragesRows from './generated/eau_pompage_ouvrages.json';
import reseauRows from './generated/eau_reseau.json';
import restrictionsRows from './generated/eau_restrictions_annees.json';
import calendrierRows from './generated/eau_restrictions_calendrier.json';
import { firstRow } from './rows';

export interface ResumeEau {
  annee_debut: number;
  annee_fin: number;
  prelevements: number;
  conformes_bact: number;
  evalues_bact: number;
  conformes_pc: number;
  non_conformes_bact: number;
  non_conformes_pc: number;
  fenetre_debut: number;
  fenetre_fin: number;
  nitrates_luynes: number;
  nitrates_max_luynes: number;
  nitrates_37: number;
  durete_luynes: number;
  durete_37: number;
  conformes_bact_fenetre_luynes: number;
  conformes_bact_37: number;
  rang_nitrates: number;
  nb_communes_nitrates: number;
  rang_durete: number | null;
  nb_communes_durete: number;
  distributeur: string | null;
}

export interface AnneeEau {
  annee: number;
  prelevements: number;
  non_conformes_bact: number;
  non_conformes_pc: number;
  nitrates_moyenne: number | null;
  nitrates_max: number | null;
}

export const resumeEau: ResumeEau = firstRow(resumeRows as ResumeEau[], 'eau_resume');
export const anneesEau: readonly AnneeEau[] = anneesRows as AnneeEau[];

/** Limite de qualité réglementaire des nitrates dans l'eau du robinet (mg/L, Code de la santé publique). */
export const LIMITE_NITRATES = 50;

/** Eau puisée sous Luynes (BNPE via Hub'eau « prélèvements »), voir data/sql/eau_pompage_*.sql. */
export interface ResumePompage {
  annee: number;
  annee_debut: number;
  m3_piscine_olympique: number;
  potable_m3: number;
  potable_m3_debut: number;
  autres_usages_m3: number;
  ouvrages_potable: number;
  ouvrages_total: number;
  ouvrages_autres_actifs: number;
}

export interface AnneePompage {
  annee: number;
  potable_m3: number | null;
  irrigation_m3: number | null;
  autre_m3: number | null;
}

export interface OuvragePompage {
  nom_ouvrage: string;
  usage: 'potable' | 'irrigation' | 'autre';
  annee: number;
  volume_m3: number;
}

export const resumePompage: ResumePompage = firstRow(pompageResumeRows as ResumePompage[], 'eau_pompage_resume');
export const anneesPompage: readonly AnneePompage[] = pompageAnneesRows as AnneePompage[];
export const ouvragesPompage: readonly OuvragePompage[] = pompageOuvragesRows as OuvragePompage[];

/** Réseau de distribution d'eau de Luynes et autres communes desservies (Hub'eau communes_udi), voir data/sql/eau_reseau.sql. */
export interface ReseauEau {
  nom_reseau: string;
  annee_premiere: number;
  annee_fin: number;
  nb_autres_communes: number;
  autres_communes: string | null;
  partage_depuis: number | null;
}

export const reseauEau: ReseauEau = firstRow(reseauRows as ReseauEau[], 'eau_reseau');

/**
 * Restrictions d'eau liées à la sécheresse (VigiEau), une ligne par année (voir data/sql/eau_restrictions_annees.sql).
 * « jours » = jours où une restriction est en vigueur, classés au niveau le plus strict de la journée.
 */
export interface AnneeRestrictions {
  annee: number;
  /** Jours fiables sous restriction : un MINIMUM quand « fiable » est faux (jours non fiables exclus). */
  jours: number;
  /** Jours de l'année où la source est jugée non fiable (arrêté à la date de début erronée). */
  jours_douteux: number;
  fiable: boolean;
  douteux_debut: string | null;
  douteux_fin: string | null;
  jours_vigilance: number;
  jours_alerte: number;
  jours_alerte_renforcee: number;
  jours_crise: number;
  premier_jour: string | null;
  dernier_jour: string | null;
  jours_37_moyenne: number;
  jours_37_max: number;
  communes_touchees: number;
  nb_communes: number;
  rang: number;
  /** Année pas encore terminée : les jours comptés vont jusqu'à « derniere_date ». */
  en_cours: boolean;
  derniere_date: string;
}

/** Calendrier d'une année : un chiffre par jour du 1er avril au 31 octobre (0 aucune, 1 vigilance … 4 crise). */
export interface CalendrierRestrictions {
  annee: number;
  jours: string;
  hors_periode: number;
}

/** Niveaux de restriction, du plus léger au plus strict (le numéro est celui du calendrier). */
export const NIVEAUX_RESTRICTION = [
  { niveau: 1, libelle: 'Vigilance', cle: 'jours_vigilance' },
  { niveau: 2, libelle: 'Alerte', cle: 'jours_alerte' },
  { niveau: 3, libelle: 'Alerte renforcée', cle: 'jours_alerte_renforcee' },
  { niveau: 4, libelle: 'Crise', cle: 'jours_crise' },
] as const;

export const restrictionsEau: readonly AnneeRestrictions[] = restrictionsRows as AnneeRestrictions[];
export const calendrierRestrictions: readonly CalendrierRestrictions[] = calendrierRows as CalendrierRestrictions[];
/** Dernière année publiée (absente seulement si l'archive était vide). */
export const restrictionsRecentes: AnneeRestrictions | undefined = restrictionsEau.at(-1);
