/**
 * Sources du thème « Revenus & emploi » : API Melodi de l'INSEE (sans clé).
 * Un appel peut porter sur plusieurs territoires (un paramètre GEO par territoire) et filtrer les dimensions
 * (ex. AGE=Y15T64) pour rester petit. Codes : COM-37139 = Luynes, DEP-37 = Indre-et-Loire, FRANCE = France.
 */
import { readFile } from 'node:fs/promises';
import type { Source } from './sources.ts';

const MELODI = 'https://api.insee.fr/melodi/data';
/** Portail open data de la CAF (Licence Ouverte) : une API par jeu, export JSON filtré à la source. */
const CAF = 'https://data.caf.fr/api/explore/v2.1/catalog/datasets';
const TROIS_TERRITOIRES = 'GEO=COM-37139&GEO=DEP-37&GEO=FRANCE';

/**
 * Dernier recensement disponible, lu dans la source « activite » déjà téléchargée (liste plus haut) :
 * le classement du chômage suit automatiquement les nouveaux millésimes de l'INSEE.
 */
async function dernierRecensement(): Promise<string> {
  const activite = JSON.parse(await readFile('data/raw/activite.json', 'utf8')) as { observations: { dimensions: { TIME_PERIOD: string } }[] };
  const annees = activite.observations.map((o) => o.dimensions.TIME_PERIOD).sort();
  const derniere = annees.at(-1);
  if (!derniere) throw new Error('aucune année dans data/raw/activite.json');
  return derniere;
}

/** Paramètres GEO=COM-xxxxx des 272 communes du département (liste API Géo déjà téléchargée). */
async function geoCommunes37(): Promise<string> {
  const communes = JSON.parse(await readFile('data/raw/communes_37.json', 'utf8')) as { code: string }[];
  return communes.map((c) => `GEO=COM-${c.code}`).join('&');
}

export const SOURCES_REVENUS: readonly Source[] = [
  {
    id: 'filosofi',
    description: 'Niveau de vie médian et taux de pauvreté — Luynes, Indre-et-Loire, France (INSEE, Filosofi)',
    url: `${MELODI}/DS_FILOSOFI_CC?${TROIS_TERRITOIRES}&FILOSOFI_MEASURE=MED_SL&FILOSOFI_MEASURE=PR_MD60&maxResult=1000`,
  },
  {
    id: 'filosofi_communes_37',
    description: "Niveau de vie médian des communes d'Indre-et-Loire (INSEE, Filosofi)",
    url: async () => `${MELODI}/DS_FILOSOFI_CC?${await geoCommunes37()}&FILOSOFI_MEASURE=MED_SL&maxResult=10000`,
  },
  {
    id: 'activite',
    description: 'Situation des 15-64 ans (emploi, chômage, études, retraite) — Luynes, Indre-et-Loire, France (INSEE, recensement)',
    url: `${MELODI}/DS_RP_EMPLOI_LR_PRINC?${TROIS_TERRITOIRES}&AGE=Y15T64&SEX=_T&EDUC=_T&maxResult=10000`,
  },
  {
    id: 'chomage_communes_37',
    description: "Actifs et chômeurs de 15-64 ans des communes d'Indre-et-Loire, dernier recensement (INSEE)",
    url: async () =>
      `${MELODI}/DS_RP_EMPLOI_LR_PRINC?${await geoCommunes37()}&AGE=Y15T64&SEX=_T&EDUC=_T&EMPSTA_ENQ=1T2&EMPSTA_ENQ=2&TIME_PERIOD=${await dernierRecensement()}&maxResult=10000`,
  },
  {
    id: 'navettes',
    description: 'Lieu de travail et moyen de transport des actifs en emploi — Luynes, Indre-et-Loire, France (INSEE, recensement)',
    url: `${MELODI}/DS_RP_NAVETTES_PRINC?${TROIS_TERRITOIRES}&maxResult=10000`,
  },
  {
    id: 'salaires',
    description: 'Salaire net mensuel moyen en équivalent temps plein, secteur privé, par sexe (INSEE, base Tous salariés)',
    url: `${MELODI}/DS_BTS_SAL_EQTP_SEX_AGE?${TROIS_TERRITOIRES}&AGE=_T&maxResult=1000`,
  },
  {
    id: 'creations_entreprises',
    description: "Créations d'entreprises à Luynes par année (INSEE, SIDE)",
    url: `${MELODI}/DS_SIDE_CREA_COM?GEO=COM-37139&ACTIVITY=_T&LEGAL_FORM=_T&SIDE_MEASURE=BURE&maxResult=1000`,
  },

  {
    id: 'caf_communes_37',
    description: "Foyers allocataires par prestation des communes d'Indre-et-Loire, décembre de chaque année (CAF, data.caf.fr)",
    url: `${CAF}/s_ben_com_f/exports/json?where=${encodeURIComponent('startswith(numcomdo, "37")')}`,
  },
  {
    id: 'caf_departement',
    description: "Foyers allocataires par prestation en Indre-et-Loire, mois par mois (CAF, data.caf.fr)",
    url: `${CAF}/s_ben_dep/exports/json?where=${encodeURIComponent('numdep="37"')}`,
  },
  {
    id: 'residences_principales_communes_37',
    description: "Résidences principales (= ménages) des communes d'Indre-et-Loire, recensements (INSEE)",
    url: async () =>
      `${MELODI}/DS_RP_LOGEMENT_PRINC?${await geoCommunes37()}&OCS=DW_MAIN&RP_MEASURE=DWELLINGS&BUILD_END=_T&NOR=_T&TDW=_T&TSH=_T&CARPARK=_T&CARS=_T&NRG_SRC=_T&L_STAY=_T&maxResult=10000`,
  },
  {
    id: 'residences_principales',
    description: 'Résidences principales (= ménages) — Luynes, Indre-et-Loire, France, par période d’achèvement de la construction (INSEE, recensement)',
    url: `${MELODI}/DS_RP_LOGEMENT_PRINC?${TROIS_TERRITOIRES}&OCS=DW_MAIN&RP_MEASURE=DWELLINGS&NOR=_T&TDW=_T&TSH=_T&CARPARK=_T&CARS=_T&NRG_SRC=_T&L_STAY=_T&maxResult=10000`,
  },
];

/**
 * Impôt sur le revenu par commune (IRCOM, DGFiP) : version filtrable publiée par la Région Centre-Val de Loire
 * (un jeu par année de revenus, « revenus-AAAA-des-foyers-fiscaux-en-region-centre-val-de-loire », Licence Ouverte 2.0).
 * On ne garde que l'Indre-et-Loire (272 communes, ≈ 90 Ko par année) au lieu des zips nationaux de ≈ 18 Mo.
 * Les montants sont en MILLIERS d'euros. Les années disponibles sont sondées à chaque construction (une nouvelle
 * année apparaît toute seule) ; la série commence en 2018 (le jeu 2018 est le plus ancien de la Région).
 * Temps de téléchargement ajouté : < 5 secondes.
 */
const IRCOM_REGION = 'https://data.centrevaldeloire.fr/api/explore/v2.1/catalog/datasets';
const IRCOM_PREMIERE_ANNEE = 2018;

async function jeuIrcomExiste(annee: number): Promise<boolean> {
  const url = `${IRCOM_REGION}/revenus-${annee}-des-foyers-fiscaux-en-region-centre-val-de-loire/records?limit=0`;
  for (let essai = 1; essai <= 3; essai++) {
    try {
      const response = await fetch(url, { signal: AbortSignal.timeout(30_000) });
      if (response.ok) return true;
      if (response.status === 404) return false;
    } catch {
      // panne réseau passagère : nouvel essai
    }
  }
  throw new Error(`jeu IRCOM ${annee} : réponse impossible après 3 essais`);
}

/** Une adresse par année de revenus publiée, de 2018 jusqu'à la première année absente. */
async function exportsIrcom(): Promise<string[]> {
  const where = encodeURIComponent('nom_departement="Indre-et-Loire"');
  const urls: string[] = [];
  for (let annee = IRCOM_PREMIERE_ANNEE; await jeuIrcomExiste(annee); annee++) {
    urls.push(`${IRCOM_REGION}/revenus-${annee}-des-foyers-fiscaux-en-region-centre-val-de-loire/exports/json?where=${where}`);
  }
  if (urls.length === 0) throw new Error('aucun jeu IRCOM trouvé');
  return urls;
}

export const SOURCES_IRCOM: readonly Source[] = [
  {
    id: 'ircom',
    description: "Impôt sur le revenu des communes d'Indre-et-Loire, une année de revenus par fichier, montants en milliers d'euros (DGFiP, IRCOM, via la Région Centre-Val de Loire)",
    url: exportsIrcom,
    format: 'fichiers',
  },
];
