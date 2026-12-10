import type { TipoInsumo } from '../registros/validacao.js';

// Catálogo de insumos agrícolas usados no Brasil, agrupados por tipo.
//
// Para os defensivos, a lista traz o PRINCÍPIO ATIVO (ex.: "Azoxistrobina"),
// e não a marca comercial: o mesmo ativo é vendido por várias empresas com
// nomes diferentes, e o ativo é o que aparece no receituário agronômico.
// Ativos proibidos no Brasil (ex.: paraquate, carbendazim, carbofurano)
// ficaram de fora.
//
// O catálogo é gravado na tabela `insumos` sempre que o servidor inicia
// (ver db.ts). Produtos que não estão aqui podem ser digitados livremente no
// aplicativo.
export const CATALOGO_INSUMOS: Record<TipoInsumo, string[]> = {
  herbicida: [
    '2,4-D', 'Acetocloro', 'Alacloro', 'Ametrina', 'Amicarbazona', 'Atrazina',
    'Bentazona', 'Carfentrazona-etílica', 'Cletodim', 'Clomazona',
    'Cloransulam-metílico', 'Clorimurom-etílico', 'Dicamba', 'Diclosulam',
    'Diquate', 'Diurom', 'Fluazifope-P-butílico', 'Flumetsulam', 'Flumioxazina',
    'Fluroxipir', 'Fomesafem', 'Glifosato', 'Glufosinato de amônio',
    'Halossulfurom-metílico', 'Haloxifope-P-metílico', 'Hexazinona', 'Imazamoxi',
    'Imazapique', 'Imazapir', 'Imazetapir', 'Indaziflam', 'Iodossulfurom-metílico',
    'Isoxaflutol', 'Lactofem', 'Mesotriona', 'Metolacloro', 'Metribuzim',
    'Metsulfurom-metílico', 'MSMA', 'Nicossulfurom', 'Oxifluorfem', 'Pendimetalina',
    'Picloram', 'Quizalofope-P-etílico', 'S-metolacloro', 'Saflufenacil',
    'Setoxidim', 'Simazina', 'Sulfentrazona', 'Tebutiurom', 'Tembotriona',
    'Triclopir', 'Trifluralina',
  ],
  inseticida: [
    'Abamectina', 'Acefato', 'Acetamiprido', 'Alfa-cipermetrina',
    'Bacillus thuringiensis', 'Benzoato de emamectina', 'Beta-ciflutrina',
    'Bifentrina', 'Buprofezina', 'Ciantraniliprole', 'Cipermetrina',
    'Clorantraniliprole', 'Clorfenapir', 'Clorfluazurom', 'Clorpirifós',
    'Clotianidina', 'Deltametrina', 'Diflubenzurom', 'Dinotefuram', 'Esfenvalerato',
    'Espinetoram', 'Espinosade', 'Espiromesifeno', 'Espirotetramate', 'Etiprole',
    'Fipronil', 'Flonicamida', 'Flubendiamida', 'Imidacloprido', 'Indoxacarbe',
    'Lambda-cialotrina', 'Lufenurom', 'Malationa', 'Metomil', 'Metoxifenozida',
    'Novalurom', 'Permetrina', 'Pimetrozina', 'Piriproxifem', 'Sulfoxaflor',
    'Tebufenozida', 'Teflubenzurom', 'Tiametoxam', 'Tiodicarbe', 'Triflumurom',
    'Zeta-cipermetrina',
  ],
  fungicida: [
    'Azoxistrobina', 'Benzovindiflupir', 'Bixafem', 'Boscalida', 'Captana',
    'Carboxina', 'Ciazofamida', 'Cimoxanil', 'Ciproconazol', 'Clorotalonil',
    'Cresoxim-metílico', 'Difenoconazol', 'Dimetomorfe', 'Enxofre', 'Epoxiconazol',
    'Famoxadona', 'Fenpropimorfe', 'Fluazinam', 'Fludioxonil', 'Fluopiram',
    'Fluoxastrobina', 'Flutriafol', 'Fluxapiroxade', 'Fosetil-alumínio',
    'Hidróxido de cobre', 'Impirfluxam', 'Iprodiona', 'Mancozebe',
    'Mefentrifluconazol', 'Metalaxil-M', 'Metconazol', 'Oxicloreto de cobre',
    'Picoxistrobina', 'Piraclostrobina', 'Procimidona', 'Propiconazol',
    'Protioconazol', 'Tebuconazol', 'Tetraconazol', 'Tiabendazol',
    'Tiofanato-metílico', 'Tiram', 'Trifloxistrobina',
  ],
  acaricida: [
    'Abamectina', 'Acrinatrina', 'Bifenazato', 'Bifentrina', 'Ciflumetofem',
    'Cihexatina', 'Clorfenapir', 'Diafentiurom', 'Enxofre', 'Espirodiclofeno',
    'Espiromesifeno', 'Etoxazol', 'Fenpiroximato', 'Fenpropatrina', 'Hexitiazoxi',
    'Milbemectina', 'Piridabem', 'Propargito',
  ],
  nematicida: [
    'Abamectina', 'Bacillus amyloliquefaciens', 'Bacillus firmus',
    'Bacillus methylotrophicus', 'Bacillus subtilis', 'Cadusafós',
    'Ciclobutrifluram', 'Fluensulfona', 'Fluopiram', 'Pochonia chlamydosporia',
    'Purpureocillium lilacinum', 'Terbufós', 'Tioxazafem', 'Trichoderma harzianum',
  ],
  adjuvante: [
    'Antiespumante', 'Condicionador de calda', 'Espalhante adesivo',
    'Óleo metilado de soja', 'Óleo mineral', 'Óleo vegetal', 'Organossiliconado',
    'Redutor de deriva', 'Redutor de pH (acidificante)', 'Sulfato de amônio',
    'Surfactante não iônico',
  ],
  fertilizante: [
    'Ácido bórico', 'Cama de frango', 'Cloreto de potássio', 'Composto orgânico',
    'DAP (fosfato diamônico)', 'Esterco bovino', 'Fosfato natural reativo',
    'MAP (fosfato monoamônico)', 'Molibdato de sódio', 'Nitrato de amônio',
    'Nitrato de cálcio', 'Nitrato de potássio', 'NPK 00-20-20', 'NPK 02-20-20',
    'NPK 04-14-08', 'NPK 05-25-15', 'NPK 08-28-16', 'NPK 10-10-10', 'NPK 20-00-20',
    'NPK 20-05-20', 'Organomineral', 'Sulfato de amônio', 'Sulfato de cobre',
    'Sulfato de magnésio', 'Sulfato de manganês', 'Sulfato de potássio',
    'Sulfato de zinco', 'Superfosfato simples', 'Superfosfato triplo',
    'Termofosfato', 'Torta de filtro', 'Ulexita', 'Ureia', 'Vinhaça',
  ],
  fertilizante_foliar: [
    'Ácidos húmicos e fúlvicos', 'Aminoácidos', 'Boro foliar', 'Cálcio e boro',
    'Cobalto e molibdênio (Co-Mo)', 'Cobre foliar', 'Enxofre foliar',
    'Extrato de algas (Ascophyllum nodosum)', 'Ferro quelatizado',
    'Fosfito de manganês', 'Fosfito de potássio', 'Magnésio foliar',
    'Manganês foliar', 'Micronutrientes (mix)', 'Molibdênio foliar',
    'Nitrogênio foliar', 'Potássio foliar', 'Silício foliar', 'Zinco foliar',
  ],
  corretivo: [
    'Cal hidratada', 'Cal virgem', 'Calcário calcítico', 'Calcário dolomítico',
    'Calcário filler', 'Calcário magnesiano', 'Escória de siderurgia',
    'Gesso agrícola', 'Óxido de magnésio', 'Pó de rocha (remineralizador)',
    'Silicato de cálcio e magnésio',
  ],
  biologico: [
    'Azospirillum brasilense', 'Bacillus amyloliquefaciens', 'Bacillus aryabhattai',
    'Bacillus megaterium', 'Bacillus subtilis', 'Bacillus thuringiensis',
    'Bacillus velezensis', 'Baculovírus', 'Beauveria bassiana',
    'Bradyrhizobium elkanii', 'Bradyrhizobium japonicum', 'Chrysoperla externa',
    'Cordyceps fumosorosea', 'Cotesia flavipes', 'Metarhizium anisopliae',
    'Pseudomonas fluorescens', 'Rhizobium tropici', 'Trichoderma asperellum',
    'Trichoderma harzianum', 'Trichogramma pretiosum',
  ],
  tratamento_sementes: [
    'Abamectina', 'Captana', 'Carboxina e tiram', 'Ciantraniliprole',
    'Clorantraniliprole', 'Clotianidina', 'Cobalto e molibdênio (Co-Mo)',
    'Fipronil', 'Fludioxonil e metalaxil-M', 'Fluxapiroxade', 'Imidacloprido',
    'Inoculante', 'Piraclostrobina, tiofanato-metílico e fipronil',
    'Polímero de recobrimento', 'Tiabendazol', 'Tiametoxam', 'Tiodicarbe', 'Tiram',
  ],
  regulador: [
    'Ácido giberélico', 'Ácido indolbutírico', 'Ácido naftalenoacético',
    'Cinetina', 'Cloreto de clormequat', 'Cloreto de mepiquat', 'Etefom',
    'Paclobutrazol', 'Proexadiona cálcica', 'Tidiazurom', 'Trinexapaque-etílico',
  ],
  outro: [
    'Cupinicida', 'Desfolhante', 'Dessecante', 'Feromônio',
    'Isca formicida (sulfluramida)', 'Maturador',
  ],
};
