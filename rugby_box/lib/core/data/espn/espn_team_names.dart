/// Noms français d'une équipe : complet et sigle.
typedef EspnTeamLabels = ({String name, String shortName});

/// Noms français des clubs, par id ESPN.
///
/// ESPN ne donne que des noms anglicisés (« Bordeaux Begles ») et des sigles
/// en doublon (« STA » pour trois clubs). Une équipe absente d'ici n'est pas
/// rejetée : le mapper se replie sur son `displayName`.
///
/// Noms complets : ceux de la LNR. Sigles : celui du club s'il est d'usage
/// courant (RCT, UBB), sinon un code de ville à 3 lettres (TLS).
const Map<String, EspnTeamLabels> espnTeamNames = {
  // Top 14, saison 2026-2027.
  '25912': (name: 'Aviron Bayonnais', shortName: 'BAY'),
  '143737': (name: 'Union Bordeaux-Bègles', shortName: 'UBB'),
  '25916': (name: 'Castres Olympique', shortName: 'CAS'),
  '25917': (name: 'ASM Clermont', shortName: 'ASM'),
  '119318': (name: 'Stade Rochelais', shortName: 'LAR'),
  '143736': (name: 'LOU Rugby', shortName: 'LOU'),
  '25918': (name: 'Montpellier Hérault Rugby', shortName: 'MHR'),
  '270567': (name: 'Section Paloise', shortName: 'PAU'),
  '25920': (name: 'USA Perpignan', shortName: 'USAP'),
  '99855': (name: 'Racing 92', shortName: 'RAC'),
  '25921': (name: 'Stade Français Paris', shortName: 'SFP'),
  '25922': (name: 'Stade Toulousain', shortName: 'TLS'),
  '25986': (name: 'RC Toulon', shortName: 'RCT'),
  '289337': (name: 'RC Vannes', shortName: 'VAN'),
};

/// Clubs étrangers croisés en coupe d'Europe (Premiership, URC, Challenge
/// Cup), par id ESPN (vus le 12/12/2026).
///
/// ESPN coupe leur nom à 3 lettres, ce qui fait des doublons (« LEI » pour
/// Leinster et Leicester). Ici, un sigle unique pour chacun ; noms d'usage
/// en France.
const Map<String, EspnTeamLabels> espnForeignClubNames = {
  // Premiership.
  '25898': (name: 'Bath Rugby', shortName: 'BAT'),
  '25899': (name: 'Bristol Bears', shortName: 'BRI'),
  '116227': (name: 'Exeter Chiefs', shortName: 'EXE'),
  '25900': (name: 'Gloucester', shortName: 'GLO'),
  '25901': (name: 'Harlequins', shortName: 'HAR'),
  '25903': (name: 'Leicester Tigers', shortName: 'LEI'),
  '25906': (name: 'Newcastle Red Bulls', shortName: 'NEW'),
  '25907': (name: 'Northampton Saints', shortName: 'NOR'),
  '25908': (name: 'Sale Sharks', shortName: 'SAL'),
  '25909': (name: 'Saracens', shortName: 'SAR'),
  // URC.
  '25927': (name: 'Benetton Trévise', shortName: 'BEN'),
  '25953': (name: 'Bulls', shortName: 'BUL'),
  '25965': (name: 'Cardiff Rugby', shortName: 'CAR'),
  '25923': (name: 'Connacht', shortName: 'CON'),
  '25967': (name: 'Dragons', shortName: 'DRA'),
  '25951': (name: 'Édimbourg', shortName: 'EDI'),
  '25952': (name: 'Glasgow Warriors', shortName: 'GLA'),
  '25924': (name: 'Leinster', shortName: 'LNS'),
  '25958': (name: 'Lions', shortName: 'LIO'),
  '25925': (name: 'Munster', shortName: 'MUN'),
  '25968': (name: 'Ospreys', shortName: 'OSP'),
  '25966': (name: 'Scarlets', shortName: 'SCA'),
  '25961': (name: 'Sharks', shortName: 'SHA'),
  '25962': (name: 'Stormers', shortName: 'STO'),
  '25926': (name: 'Ulster', shortName: 'ULS'),
  '167124': (name: 'Zebre Parma', shortName: 'ZEB'),
  // Challenge Cup.
  '289460': (name: 'Black Lion', shortName: 'BLK'),
  '25955': (name: 'Cheetahs', shortName: 'CHE'),
  '289766': (name: 'US Montauban', shortName: 'MTB'),
};

/// Noms français des sélections nationales, par id ESPN (vus le 10/12/2026
/// dans les Six Nations, la Nations Championship et la Coupe du monde).
///
/// À part de [espnTeamNames] : celle-ci sert aussi à la liste des favoris.
const Map<String, EspnTeamLabels> espnNationNames = {
  '1': (name: 'Angleterre', shortName: 'ANG'),
  '2': (name: 'Écosse', shortName: 'ECO'),
  '3': (name: 'Irlande', shortName: 'IRL'),
  '4': (name: 'Pays de Galles', shortName: 'GAL'),
  '5': (name: 'Afrique du Sud', shortName: 'AFS'),
  '6': (name: 'Australie', shortName: 'AUS'),
  '8': (name: 'Nouvelle-Zélande', shortName: 'NZL'),
  '9': (name: 'France', shortName: 'FRA'),
  '10': (name: 'Argentine', shortName: 'ARG'),
  '12': (name: 'Roumanie', shortName: 'ROU'),
  '14': (name: 'Fidji', shortName: 'FID'),
  '20': (name: 'Italie', shortName: 'ITA'),
  '23': (name: 'Japon', shortName: 'JAP'),
  '25': (name: 'Canada', shortName: 'CAN'),
  '27': (name: 'Portugal', shortName: 'POR'),
  '29': (name: 'Uruguay', shortName: 'URU'),
  '81': (name: 'Géorgie', shortName: 'GEO'),
  '289211': (name: 'Espagne', shortName: 'ESP'),
  '289243': (name: 'Chili', shortName: 'CHI'),
};

/// Clubs et sélections : la table que les mappers utilisent.
const Map<String, EspnTeamLabels> espnAllTeamLabels = {
  ...espnTeamNames,
  ...espnForeignClubNames,
  ...espnNationNames,
};
