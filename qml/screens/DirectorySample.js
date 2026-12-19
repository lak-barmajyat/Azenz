.pragma library

var clients = [
    {id: 1, code: "CL-001", name: "Atlas Négoce SARL", description: "Commerce de gros et distribution de matériel informatique et bureautique"},
    {id: 2, code: "CL-002", name: "Maghreb Équipements", description: "Fourniture d'équipements industriels, outillage et sécurité au travail"},
    {id: 3, code: "CL-003", name: "Casablanca Distribution", description: "Centrale d'achat et approvisionnement multi-sites pour PME"},
    {id: 4, code: "CL-004", name: "Tanger Logistique Pro", description: "Transport national, transit portuaire et entreposage sous douane"},
    {id: 5, code: "CL-005", name: "Marrakech Hôtellerie", description: "Gestion d'établissements hôteliers et équipements de réception"},
    {id: 6, code: "CL-006", name: "Rabat Tech Services", description: "Intégration réseaux, vidéosurveillance IP et maintenance informatique"},
    {id: 7, code: "CL-007", name: "Agadir Agro-Industrie", description: "Conditionnement agricole, chaîne du froid et matériel d'emballage"},
    {id: 8, code: "CL-008", name: "Fès Constructions", description: "Entreprise générale de bâtiment, gros œuvre et génie civil"},
    {id: 9, code: "CL-009", name: "Oujda Matériaux", description: "Négoce de matériaux de construction, quincaillerie et électricité"},
    {id: 10, code: "CL-010", name: "Kénitra Câblage", description: "Fabrication et assemblage de faisceaux électriques automobiles"}
];

var suppliers = [
    {id: 1, code: "FRN-001", name: "Maroc Tech Import", description: "Grossiste et importateur de matériel informatique, serveurs et périphériques"},
    {id: 2, code: "FRN-002", name: "Atlas Câblage & Réseaux", description: "Fournisseur de câbles réseau Cat6, baies de brassage et fibre optique"},
    {id: 3, code: "FRN-003", name: "Maghreb Énergie Industrielle", description: "Distribution d'onduleurs, groupes électrogènes et équipements électriques"},
    {id: 4, code: "FRN-004", name: "Casablanca Bureautique Pro", description: "Fourniture d'imprimantes laser, consommables et mobilier de bureau"},
    {id: 5, code: "FRN-005", name: "Tanger Logistique & Transit", description: "Prestataire de transport national, fret routier et dédouanement"},
    {id: 6, code: "FRN-006", name: "Souss Outillage & Quincaillerie", description: "Négoce d'outillage industriel, EPI et matériel de maintenance"},
    {id: 7, code: "FRN-007", name: "Rabat Security Systems", description: "Importation de caméras IP, enregistreurs NVR et contrôle d'accès"},
    {id: 8, code: "FRN-008", name: "Fès Emballage & Conditionnement", description: "Fabrication de cartons, palettes et films d'emballage industriel"},
    {id: 9, code: "FRN-009", name: "Oujda Matériaux & Négoce", description: "Fournisseur de matériaux de construction et équipements de chantier"},
    {id: 10, code: "FRN-010", name: "Kénitra Solutions Cloud", description: "Services d'hébergement, licences logicielles et maintenance IT"}
];

var families = [
    {id: 1, code: "FAM-INFO", name: "Informatique", description: "Ordinateurs portables, postes fixes, écrans et périphériques IT", type: "Marchandise", vat: 20, stockTracked: true},
    {id: 2, code: "FAM-RES", name: "Réseaux & Câblage", description: "Switchs, routeurs, baies de brassage et câbles Cat6/Cat6a", type: "Marchandise", vat: 20, stockTracked: true},
    {id: 3, code: "FAM-ELEC", name: "Matériel Électrique", description: "Disjoncteurs, tableaux électriques, câbles et éclairage industriel", type: "Marchandise", vat: 20, stockTracked: true},
    {id: 4, code: "FAM-ONDU", name: "Énergie & Onduleurs", description: "Onduleurs line-interactive, online et régulateurs de tension", type: "Marchandise", vat: 20, stockTracked: true},
    {id: 5, code: "FAM-SERV", name: "Services techniques", description: "Installation sur site, maintenance préventive et dépannage", type: "Service", vat: 20, stockTracked: false},
    {id: 6, code: "FAM-BUR", name: "Bureautique", description: "Imprimantes laser, scanners, consommables et papier A4", type: "Marchandise", vat: 20, stockTracked: true},
    {id: 7, code: "FAM-SEC", name: "Sécurité & Vidéosurveillance", description: "Caméras IP, enregistreurs NVR et contrôle d'accès biométrique", type: "Marchandise", vat: 20, stockTracked: true},
    {id: 8, code: "FAM-OUT", name: "Outillage Industriel", description: "Perceuses, multimètres, pinces à sertir et équipements de mesure", type: "Marchandise", vat: 20, stockTracked: true},
    {id: 9, code: "FAM-TRANS", name: "Transport & Logistique", description: "Frais de livraison nationale et manutention sur site", type: "Service", vat: 14, stockTracked: false},
    {id: 10, code: "FAM-FORM", name: "Formation & Conseil", description: "Sessions de formation utilisateurs et audit infrastructure", type: "Service", vat: 10, stockTracked: false}
];
