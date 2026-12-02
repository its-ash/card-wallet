import 'package:flutter/material.dart';

import 'card_model.dart';

class BankInfo {
  const BankInfo({
    required this.id,
    required this.name,
    required this.shortName,
    required this.logoAsset,
    required this.defaultDesignId,
    this.keywords = const [],
    this.binPrefixes = const [],
    this.logoMultiColor = false,
  });

  final String id;
  final String name;
  final String shortName;
  final String logoAsset;
  final String defaultDesignId;
  final List<String> keywords;
  final List<String> binPrefixes;
  final bool logoMultiColor;
}

class CardDesign {
  const CardDesign({
    required this.id,
    required this.bankId,
    required this.name,
    required this.gradient,
    required this.accent,
    this.darkText = false,
    this.keywords = const [],
    this.tierLabel = '',
    this.metallic = false,
  });

  final String id;
  final String bankId;
  final String name;
  final List<Color> gradient;
  final Color accent;
  final bool darkText;
  final List<String> keywords;
  final String tierLabel;
  final bool metallic;

  Color get inkColor => darkText ? const Color(0xFF101318) : Colors.white;
  Color get mutedInkColor => darkText
      ? const Color(0xFF101318).withValues(alpha: 0.72)
      : Colors.white.withValues(alpha: 0.78);
}

class BankDetection {
  const BankDetection({
    required this.bank,
    required this.design,
    required this.network,
  });

  final BankInfo bank;
  final CardDesign design;
  final CardNetwork network;
}

class BankCatalog {
  BankCatalog._();

  static const List<BankInfo> banks = [
    BankInfo(
      id: 'hdfc',
      name: 'HDFC Bank',
      shortName: 'HDFC BANK',
      logoAsset: 'assets/logos/hdfc.svg',
      defaultDesignId: 'hdfc_classic',
      keywords: ['hdfc', 'regalia', 'infinia', 'millennia', 'diners club black', 'moneyback', 'tata neu', 'swiggy hdfc', 'freedom'],
      binPrefixes: ['437551', '409907', '412904', '434676', '485498', '524178', '532702', '552260', '652150'],
    ),
    BankInfo(
      id: 'sbi',
      name: 'SBI Card',
      shortName: 'SBI',
      logoAsset: 'assets/logos/sbi.svg',
      defaultDesignId: 'sbi_blue',
      keywords: ['sbi', 'state bank', 'simplyclick', 'simplysave', 'sbi cashback', 'sbi elite', 'sbi prime', 'aurum', 'yono'],
      binPrefixes: ['437748', '459150', '472642', '517636', '526419', '607094', '652198', '652202'],
    ),
    BankInfo(
      id: 'icici',
      name: 'ICICI Bank',
      shortName: 'ICICI BANK',
      logoAsset: 'assets/logos/icici.svg',
      defaultDesignId: 'icici_coral',
      keywords: ['icici', 'amazon pay', 'sapphiro', 'rubyx', 'emeralde', 'coral', 'platinum chip', 'makemytrip icici'],
      binPrefixes: ['402925', '431581', '447747', '457952', '524368', '541990', '607440'],
    ),
    BankInfo(
      id: 'axis',
      name: 'Axis Bank',
      shortName: 'AXIS BANK',
      logoAsset: 'assets/logos/axis.svg',
      defaultDesignId: 'axis_burgundy',
      keywords: ['axis', 'magnus', 'atlas', 'flipkart axis', 'axis ace', 'airtel axis', 'my zone', 'vistara', 'burgundy', 'select'],
      binPrefixes: ['403018', '421623', '451457', '512652', '524148', '549752'],
    ),
    BankInfo(
      id: 'kotak',
      name: 'Kotak Mahindra',
      shortName: 'KOTAK',
      logoAsset: 'assets/logos/kotak.svg',
      defaultDesignId: 'kotak_crimson',
      keywords: ['kotak', '811', 'mahindra', 'zen signature', 'league platinum', 'mojo'],
      binPrefixes: ['416021', '428305', '468806', '519619', '524189'],
    ),
    BankInfo(
      id: 'idfc',
      name: 'IDFC FIRST Bank',
      shortName: 'IDFC FIRST',
      logoAsset: 'assets/logos/idfc.svg',
      defaultDesignId: 'idfc_maroon',
      keywords: ['idfc', 'first wealth', 'first select', 'first millennia', 'first classic', 'first wow'],
      binPrefixes: ['406584', '437525', '461790', '512264'],
    ),
    BankInfo(
      id: 'indusind',
      name: 'IndusInd Bank',
      shortName: 'INDUSIND',
      logoAsset: 'assets/logos/indusind.svg',
      defaultDesignId: 'indusind_wine',
      keywords: ['indusind', 'legend', 'pinnacle', 'eazydiner', 'tiger', 'aura edge'],
      binPrefixes: ['414767', '434168', '514834', '545921'],
    ),
    BankInfo(
      id: 'amex',
      name: 'American Express',
      shortName: 'AMEX',
      logoAsset: 'assets/logos/amex.svg',
      defaultDesignId: 'amex_platinum',
      keywords: ['american express', 'amex', 'membership rewards', 'mrcc', 'smartearn', 'platinum travel', 'centurion'],
      binPrefixes: ['3747', '3769', '3770', '34'],
    ),
    BankInfo(
      id: 'onecard',
      name: 'OneCard',
      shortName: 'ONECARD',
      logoAsset: 'assets/logos/onecard.svg',
      defaultDesignId: 'onecard_metal',
      keywords: ['onecard', 'one card', 'fpl technologies', 'bob financial onecard'],
      binPrefixes: ['416646', '429368'],
    ),
    BankInfo(
      id: 'yes',
      name: 'YES Bank',
      shortName: 'YES BANK',
      logoAsset: 'assets/logos/yes.svg',
      defaultDesignId: 'yes_royal',
      keywords: ['yes bank', 'yes first', 'kiwi', 'marquee', 'reserv', 'prosperity'],
      binPrefixes: ['401760', '462247', '519612'],
    ),
    BankInfo(
      id: 'rbl',
      name: 'RBL Bank',
      shortName: 'RBL BANK',
      logoAsset: 'assets/logos/rbl.svg',
      defaultDesignId: 'rbl_indigo',
      keywords: ['rbl', 'shoprite', 'play', 'cookies', 'world safari', 'insignia'],
      binPrefixes: ['411773', '512961', '541880'],
    ),
    BankInfo(
      id: 'au',
      name: 'AU Small Finance',
      shortName: 'AU BANK',
      logoAsset: 'assets/logos/au.svg',
      defaultDesignId: 'au_purple',
      keywords: ['au small finance', 'au bank', 'ixigo au', 'zenith', 'vetta', 'lit'],
      binPrefixes: ['404850', '465726'],
    ),
    BankInfo(
      id: 'federal',
      name: 'Federal Bank',
      shortName: 'FEDERAL',
      logoAsset: 'assets/logos/federal.svg',
      defaultDesignId: 'federal_cobalt',
      keywords: ['federal bank', 'scapia', 'celesta', 'imperio', 'signet', 'fi money', 'jupiter'],
      binPrefixes: ['412196', '434401', '459180'],
    ),
    BankInfo(
      id: 'bob',
      name: 'Bank of Baroda',
      shortName: 'BOBCARD',
      logoAsset: 'assets/logos/bob.svg',
      defaultDesignId: 'bob_orange',
      keywords: ['bank of baroda', 'bobcard', 'bob financial', 'eterna', 'premier', 'snapdeal bob'],
      binPrefixes: ['421434', '512862', '606985'],
    ),
    BankInfo(
      id: 'pnb',
      name: 'Punjab National Bank',
      shortName: 'PNB',
      logoAsset: 'assets/logos/pnb.svg',
      defaultDesignId: 'pnb_maroon',
      keywords: ['punjab national', 'pnb', 'rupay select pnb'],
      binPrefixes: ['405295', '508532', '607027'],
    ),
    BankInfo(
      id: 'canara',
      name: 'Canara Bank',
      shortName: 'CANARA',
      logoAsset: 'assets/logos/canara.svg',
      defaultDesignId: 'canara_sky',
      keywords: ['canara'],
      binPrefixes: ['406716', '508548', '607396'],
    ),
    BankInfo(
      id: 'union',
      name: 'Union Bank',
      shortName: 'UNION BANK',
      logoAsset: 'assets/logos/union.svg',
      defaultDesignId: 'union_crimson',
      keywords: ['union bank'],
      binPrefixes: ['402022', '607165'],
    ),
    BankInfo(
      id: 'hsbc',
      name: 'HSBC',
      shortName: 'HSBC',
      logoAsset: 'assets/logos/hsbc.svg',
      defaultDesignId: 'hsbc_slate',
      keywords: ['hsbc', 'live+', 'premier hsbc'],
      binPrefixes: ['403766', '428622', '512618'],
    ),
    BankInfo(
      id: 'sc',
      name: 'Standard Chartered',
      shortName: 'STD CHARTERED',
      logoAsset: 'assets/logos/sc.svg',
      defaultDesignId: 'sc_emerald',
      keywords: ['standard chartered', 'stanchart', 'smart credit', 'ultimate sc', 'easemytrip'],
      binPrefixes: ['403011', '421611', '549750'],
    ),
    BankInfo(
      id: 'paytm',
      name: 'Paytm',
      shortName: 'PAYTM',
      logoAsset: 'assets/logos/paytm.svg',
      defaultDesignId: 'paytm_azure',
      keywords: ['paytm'],
      binPrefixes: [],
    ),
    BankInfo(
      id: 'jio',
      name: 'Jio Payments',
      shortName: 'JIO',
      logoAsset: 'assets/logos/jio.svg',
      defaultDesignId: 'jio_cobalt',
      keywords: ['jio'],
      binPrefixes: [],
    ),
    BankInfo(
      id: 'revolut',
      name: 'Revolut',
      shortName: 'Revolut',
      logoAsset: 'assets/logos/revolut.svg',
      defaultDesignId: 'revolut_violet',
      keywords: ['revolut'],
      binPrefixes: ['416598', '535456'],
    ),
    BankInfo(
      id: 'monzo',
      name: 'Monzo',
      shortName: 'monzo',
      logoAsset: 'assets/logos/monzo.svg',
      defaultDesignId: 'monzo_coral',
      keywords: ['monzo'],
      binPrefixes: ['535522'],
    ),
    BankInfo(
      id: 'chase',
      name: 'Chase',
      shortName: 'CHASE',
      logoAsset: 'assets/logos/chase.svg',
      defaultDesignId: 'chase_sapphire',
      keywords: ['chase', 'sapphire', 'freedom unlimited'],
      binPrefixes: ['414720', '424631', '426684'],
    ),
    BankInfo(
      id: 'barclays',
      name: 'Barclays',
      shortName: 'BARCLAYS',
      logoAsset: 'assets/logos/barclays.svg',
      defaultDesignId: 'barclays_cyan',
      keywords: ['barclays', 'barclaycard'],
      binPrefixes: ['4929'],
    ),
    BankInfo(
      id: 'bofa',
      name: 'Bank of America',
      shortName: 'BANK OF AMERICA',
      logoAsset: 'assets/logos/bofa.svg',
      defaultDesignId: 'bofa_red',
      keywords: ['bank of america', 'bofa'],
      binPrefixes: ['431307'],
    ),
    BankInfo(
      id: 'generic',
      name: 'Other Bank',
      shortName: 'CARD',
      logoAsset: 'assets/logos/generic.svg',
      defaultDesignId: 'generic_obsidian',
    ),
  ];

  static const List<CardDesign> designs = [
    // HDFC Bank skins
    CardDesign(
      id: 'hdfc_classic',
      bankId: 'hdfc',
      name: 'HDFC Navy',
      gradient: [Color(0xFF003B73), Color(0xFF0A1D3B)],
      accent: Color(0xFFED232A),
      tierLabel: 'Classic',
    ),
    CardDesign(
      id: 'hdfc_regalia',
      bankId: 'hdfc',
      name: 'Regalia Gold',
      gradient: [Color(0xFF1A2238), Color(0xFF3E3019), Color(0xFF141824)],
      accent: Color(0xFFE5B94E),
      keywords: ['regalia'],
      tierLabel: 'Regalia Gold',
      metallic: true,
    ),
    CardDesign(
      id: 'hdfc_infinia',
      bankId: 'hdfc',
      name: 'Infinia Metal',
      gradient: [Color(0xFF141519), Color(0xFF2B2D36), Color(0xFF0F1014)],
      accent: Color(0xFFD4AF37),
      keywords: ['infinia'],
      tierLabel: 'Infinia',
      metallic: true,
    ),
    CardDesign(
      id: 'hdfc_millennia',
      bankId: 'hdfc',
      name: 'Millennia',
      gradient: [Color(0xFF0E4D64), Color(0xFF137177), Color(0xFF0A2E3D)],
      accent: Color(0xFF56CCF2),
      keywords: ['millennia'],
      tierLabel: 'Millennia',
    ),
    CardDesign(
      id: 'hdfc_swiggy',
      bankId: 'hdfc',
      name: 'Swiggy HDFC',
      gradient: [Color(0xFFFC8019), Color(0xFFE23744)],
      accent: Color(0xFFFFD166),
      keywords: ['swiggy'],
      tierLabel: 'Swiggy',
    ),
    CardDesign(
      id: 'hdfc_tataneu',
      bankId: 'hdfc',
      name: 'Tata Neu Infinity',
      gradient: [Color(0xFF2C134F), Color(0xFF5A189A), Color(0xFF1A0B2E)],
      accent: Color(0xFFE0AAFF),
      keywords: ['tata neu', 'neu'],
      tierLabel: 'Tata Neu',
    ),

    // SBI Card skins
    CardDesign(
      id: 'sbi_blue',
      bankId: 'sbi',
      name: 'SBI Blue',
      gradient: [Color(0xFF1D4ED8), Color(0xFF1E3A8A)],
      accent: Color(0xFF38BDF8),
      tierLabel: 'SBI Card',
    ),
    CardDesign(
      id: 'sbi_cashback',
      bankId: 'sbi',
      name: 'SBI Cashback',
      gradient: [Color(0xFF0D1B2A), Color(0xFF1B3A5C), Color(0xFF0077B6)],
      accent: Color(0xFF00F5D4),
      keywords: ['cashback'],
      tierLabel: 'Cashback',
      metallic: true,
    ),
    CardDesign(
      id: 'sbi_simplyclick',
      bankId: 'sbi',
      name: 'SimplyCLICK',
      gradient: [Color(0xFF3B82F6), Color(0xFF6D28D9)],
      accent: Color(0xFFFDE047),
      keywords: ['simplyclick', 'simplysave'],
      tierLabel: 'SimplyCLICK',
    ),
    CardDesign(
      id: 'sbi_elite',
      bankId: 'sbi',
      name: 'SBI Elite',
      gradient: [Color(0xFF27272A), Color(0xFF52525B), Color(0xFF18181B)],
      accent: Color(0xFFE4E4E7),
      keywords: ['elite', 'prime', 'aurum'],
      tierLabel: 'ELITE',
      metallic: true,
    ),

    // ICICI Bank skins
    CardDesign(
      id: 'icici_coral',
      bankId: 'icici',
      name: 'ICICI Coral',
      gradient: [Color(0xFFB43E1A), Color(0xFF8B1E1E), Color(0xFF591418)],
      accent: Color(0xFFF97316),
      keywords: ['coral'],
      tierLabel: 'Coral',
    ),
    CardDesign(
      id: 'icici_amazon',
      bankId: 'icici',
      name: 'Amazon Pay ICICI',
      gradient: [Color(0xFF181A1F), Color(0xFF282D37), Color(0xFF111317)],
      accent: Color(0xFFFF9900),
      keywords: ['amazon', 'amazon pay'],
      tierLabel: 'Amazon Pay',
      metallic: true,
    ),
    CardDesign(
      id: 'icici_sapphiro',
      bankId: 'icici',
      name: 'Sapphiro',
      gradient: [Color(0xFF0F296B), Color(0xFF1E40AF), Color(0xFF091A44)],
      accent: Color(0xFF93C5FD),
      keywords: ['sapphiro', 'emeralde'],
      tierLabel: 'Sapphiro',
      metallic: true,
    ),
    CardDesign(
      id: 'icici_rubyx',
      bankId: 'icici',
      name: 'Rubyx',
      gradient: [Color(0xFF7F1D1D), Color(0xFFB91C1C), Color(0xFF450A0A)],
      accent: Color(0xFFFCA5A5),
      keywords: ['rubyx'],
      tierLabel: 'Rubyx',
    ),

    // Axis Bank skins
    CardDesign(
      id: 'axis_burgundy',
      bankId: 'axis',
      name: 'Axis Burgundy',
      gradient: [Color(0xFF881337), Color(0xFF4C0519)],
      accent: Color(0xFFFDA4AF),
      tierLabel: 'Axis Bank',
    ),
    CardDesign(
      id: 'axis_ace',
      bankId: 'axis',
      name: 'Axis Ace',
      gradient: [Color(0xFF1C1917), Color(0xFF44403C), Color(0xFF0C0A09)],
      accent: Color(0xFFFBBF24),
      keywords: ['ace'],
      tierLabel: 'ACE',
      metallic: true,
    ),
    CardDesign(
      id: 'axis_flipkart',
      bankId: 'axis',
      name: 'Flipkart Axis',
      gradient: [Color(0xFF1D4ED8), Color(0xFF2874F0), Color(0xFF0F2B6B)],
      accent: Color(0xFFFFE500),
      keywords: ['flipkart'],
      tierLabel: 'Flipkart',
    ),
    CardDesign(
      id: 'axis_airtel',
      bankId: 'axis',
      name: 'Airtel Axis',
      gradient: [Color(0xFFD90429), Color(0xFF8D0801)],
      accent: Color(0xFFFFFFFF),
      keywords: ['airtel'],
      tierLabel: 'Airtel',
    ),
    CardDesign(
      id: 'axis_magnus',
      bankId: 'axis',
      name: 'Magnus / Atlas',
      gradient: [Color(0xFF1E1320), Color(0xFF581C47), Color(0xFF120B14)],
      accent: Color(0xFFE9B872),
      keywords: ['magnus', 'atlas', 'reserve'],
      tierLabel: 'Magnus',
      metallic: true,
    ),

    // Other Indian & Global Banks
    CardDesign(
      id: 'kotak_crimson',
      bankId: 'kotak',
      name: 'Kotak Crimson',
      gradient: [Color(0xFFDC2626), Color(0xFF0F2952)],
      accent: Color(0xFFFFFFFF),
      tierLabel: 'Kotak',
    ),
    CardDesign(
      id: 'idfc_maroon',
      bankId: 'idfc',
      name: 'IDFC FIRST',
      gradient: [Color(0xFF7B112B), Color(0xFF3E0A18)],
      accent: Color(0xFFE2C275),
      tierLabel: 'FIRST',
      metallic: true,
    ),
    CardDesign(
      id: 'indusind_wine',
      bankId: 'indusind',
      name: 'IndusInd Wine',
      gradient: [Color(0xFF6B1426), Color(0xFF2F0911)],
      accent: Color(0xFFF3C677),
      tierLabel: 'Legend',
    ),
    CardDesign(
      id: 'amex_platinum',
      bankId: 'amex',
      name: 'Amex Platinum',
      gradient: [Color(0xFFD6DAE0), Color(0xFF9EA6B2), Color(0xFFE5E8ED)],
      accent: Color(0xFF1E293B),
      darkText: true,
      keywords: ['platinum'],
      tierLabel: 'PLATINUM',
      metallic: true,
    ),
    CardDesign(
      id: 'amex_gold',
      bankId: 'amex',
      name: 'Amex Gold / MRCC',
      gradient: [Color(0xFFD8B268), Color(0xFFA87C32), Color(0xFFE3C47E)],
      accent: Color(0xFF291D0A),
      darkText: true,
      keywords: ['gold', 'mrcc', 'membership'],
      tierLabel: 'GOLD',
      metallic: true,
    ),
    CardDesign(
      id: 'amex_blue',
      bankId: 'amex',
      name: 'Amex Blue',
      gradient: [Color(0xFF006FCF), Color(0xFF003B73)],
      accent: Color(0xFF7DD3FC),
      keywords: ['smartearn'],
      tierLabel: 'SMARTEARN',
    ),
    CardDesign(
      id: 'onecard_metal',
      bankId: 'onecard',
      name: 'OneCard Metal',
      gradient: [Color(0xFF121316), Color(0xFF25282E), Color(0xFF090A0C)],
      accent: Color(0xFFD4D4D8),
      tierLabel: 'METAL',
      metallic: true,
    ),
    CardDesign(
      id: 'yes_royal',
      bankId: 'yes',
      name: 'YES Royal Blue',
      gradient: [Color(0xFF0057A8), Color(0xFF002B5C)],
      accent: Color(0xFFEF4444),
      tierLabel: 'YES',
    ),
    CardDesign(
      id: 'rbl_indigo',
      bankId: 'rbl',
      name: 'RBL Indigo',
      gradient: [Color(0xFF1E2D6B), Color(0xFF10183D)],
      accent: Color(0xFFEF4444),
      tierLabel: 'RBL',
    ),
    CardDesign(
      id: 'au_purple',
      bankId: 'au',
      name: 'AU Royal Purple',
      gradient: [Color(0xFF581C87), Color(0xFF3B0764)],
      accent: Color(0xFFFB923C),
      tierLabel: 'AU',
    ),
    CardDesign(
      id: 'federal_cobalt',
      bankId: 'federal',
      name: 'Federal Cobalt',
      gradient: [Color(0xFF004C97), Color(0xFF00274D)],
      accent: Color(0xFFFACC15),
      tierLabel: 'Federal',
    ),
    CardDesign(
      id: 'bob_orange',
      bankId: 'bob',
      name: 'BOB Vermilion',
      gradient: [Color(0xFFEA580C), Color(0xFF9A3412)],
      accent: Color(0xFFFDE68A),
      tierLabel: 'BOBCARD',
    ),
    CardDesign(
      id: 'pnb_maroon',
      bankId: 'pnb',
      name: 'PNB Maroon',
      gradient: [Color(0xFF831843), Color(0xFF4A0A26)],
      accent: Color(0xFFFACC15),
      tierLabel: 'PNB',
    ),
    CardDesign(
      id: 'canara_sky',
      bankId: 'canara',
      name: 'Canara Sky',
      gradient: [Color(0xFF0284C7), Color(0xFF075985)],
      accent: Color(0xFFFACC15),
      tierLabel: 'Canara',
    ),
    CardDesign(
      id: 'union_crimson',
      bankId: 'union',
      name: 'Union Crimson',
      gradient: [Color(0xFFB91C1C), Color(0xFF1E3A8A)],
      accent: Color(0xFFFFFFFF),
      tierLabel: 'Union',
    ),
    CardDesign(
      id: 'hsbc_slate',
      bankId: 'hsbc',
      name: 'HSBC Slate',
      gradient: [Color(0xFF18181B), Color(0xFF3F3F46), Color(0xFF09090B)],
      accent: Color(0xFFDB0011),
      tierLabel: 'HSBC',
      metallic: true,
    ),
    CardDesign(
      id: 'sc_emerald',
      bankId: 'sc',
      name: 'Standard Chartered',
      gradient: [Color(0xFF047857), Color(0xFF0B3B5E)],
      accent: Color(0xFF34D399),
      tierLabel: 'SC',
    ),
    CardDesign(
      id: 'paytm_azure',
      bankId: 'paytm',
      name: 'Paytm Azure',
      gradient: [Color(0xFF002970), Color(0xFF00BAF2)],
      accent: Color(0xFFFFFFFF),
      tierLabel: 'Paytm',
    ),
    CardDesign(
      id: 'jio_cobalt',
      bankId: 'jio',
      name: 'Jio Cobalt',
      gradient: [Color(0xFF0F3CC9), Color(0xFF092175)],
      accent: Color(0xFF93C5FD),
      tierLabel: 'Jio',
    ),
    CardDesign(
      id: 'revolut_violet',
      bankId: 'revolut',
      name: 'Revolut Gradient',
      gradient: [Color(0xFF6366F1), Color(0xFF1D4ED8)],
      accent: Color(0xFFE0E7FF),
      tierLabel: 'Standard',
    ),
    CardDesign(
      id: 'monzo_coral',
      bankId: 'monzo',
      name: 'Monzo Hot Coral',
      gradient: [Color(0xFFFF5A4E), Color(0xFFE84236)],
      accent: Color(0xFFFFFFFF),
      tierLabel: 'Hot Coral',
    ),
    CardDesign(
      id: 'chase_sapphire',
      bankId: 'chase',
      name: 'Chase Sapphire',
      gradient: [Color(0xFF1E3A8A), Color(0xFF0F172A)],
      accent: Color(0xFF60A5FA),
      tierLabel: 'Sapphire',
      metallic: true,
    ),
    CardDesign(
      id: 'barclays_cyan',
      bankId: 'barclays',
      name: 'Barclays Cyan',
      gradient: [Color(0xFF00AEEF), Color(0xFF005B8F)],
      accent: Color(0xFFFFFFFF),
      tierLabel: 'Barclays',
    ),
    CardDesign(
      id: 'bofa_red',
      bankId: 'bofa',
      name: 'Bank of America',
      gradient: [Color(0xFFDC2626), Color(0xFF7F1D1D)],
      accent: Color(0xFFFFFFFF),
      tierLabel: 'Customized',
    ),

    // Generic finishes
    CardDesign(
      id: 'generic_obsidian',
      bankId: 'generic',
      name: 'Matte Obsidian',
      gradient: [Color(0xFF1C1F26), Color(0xFF0E1015)],
      accent: Color(0xFF94A3B8),
      metallic: true,
    ),
    CardDesign(
      id: 'generic_emerald',
      bankId: 'generic',
      name: 'Forest Emerald',
      gradient: [Color(0xFF065F46), Color(0xFF022C22)],
      accent: Color(0xFF34D399),
    ),
    CardDesign(
      id: 'generic_gold',
      bankId: 'generic',
      name: 'Brushed Gold',
      gradient: [Color(0xFFD6AE60), Color(0xFF966E24)],
      accent: Color(0xFF1F1606),
      darkText: true,
      metallic: true,
    ),
    CardDesign(
      id: 'generic_coral',
      bankId: 'generic',
      name: 'Sunset Coral',
      gradient: [Color(0xFFFF5E4D), Color(0xFFD93829)],
      accent: Color(0xFFFFFFFF),
    ),
    CardDesign(
      id: 'generic_cobalt',
      bankId: 'generic',
      name: 'Royal Cobalt',
      gradient: [Color(0xFF2563EB), Color(0xFF1E3A8A)],
      accent: Color(0xFF93C5FD),
    ),
  ];

  static BankInfo bankById(String id) => banks.firstWhere(
        (b) => b.id == id,
        orElse: () => banks.last,
      );

  static CardDesign designById(String id) => designs.firstWhere(
        (d) => d.id == id,
        orElse: () => designs.firstWhere((d) => d.id == 'generic_obsidian'),
      );

  static List<CardDesign> designsForBank(String bankId) {
    final specific = designs.where((d) => d.bankId == bankId).toList();
    if (bankId == 'generic') return specific;
    final generic = designs.where((d) => d.bankId == 'generic').toList();
    return [...specific, ...generic];
  }

  /// Auto-detect card network from card digits (IIN / BIN prefix).
  static CardNetwork detectNetwork(String raw) {
    final d = CardItem.digitsOnly(raw);
    if (d.isEmpty) return CardNetwork.unknown;
    if (d.startsWith('34') || d.startsWith('37')) return CardNetwork.amex;
    if (d.startsWith('4')) return CardNetwork.visa;
    // RuPay prefixes in India: 60 (not 6011), 6521-6522, 81, 82, 508
    if (d.startsWith('508') ||
        d.startsWith('6521') ||
        d.startsWith('6522') ||
        d.startsWith('81') ||
        d.startsWith('82') ||
        (d.startsWith('60') && !d.startsWith('6011'))) {
      return CardNetwork.rupay;
    }
    if (d.length >= 2) {
      final p2 = int.tryParse(d.substring(0, 2)) ?? 0;
      if (p2 >= 51 && p2 <= 55) return CardNetwork.mastercard;
      if (p2 == 36 || p2 == 38) return CardNetwork.diners;
    }
    if (d.length >= 4) {
      final p4 = int.tryParse(d.substring(0, 4)) ?? 0;
      if (p4 >= 2221 && p4 <= 2720) return CardNetwork.mastercard;
      if (p4 == 6011) return CardNetwork.discover;
    }
    if (d.length >= 3) {
      final p3 = int.tryParse(d.substring(0, 3)) ?? 0;
      if (p3 >= 300 && p3 <= 305) return CardNetwork.diners;
      if (p3 >= 644 && p3 <= 649) return CardNetwork.discover;
    }
    if (d.startsWith('65')) return CardNetwork.rupay;
    return CardNetwork.unknown;
  }

  /// Auto-detect bank and specific card design from OCR text and/or BIN digits.
  static BankDetection detectBankAndDesign({
    String ocrText = '',
    String digits = '',
  }) {
    final cleanDigits = CardItem.digitsOnly(digits);
    final network = detectNetwork(cleanDigits);
    final lower = ocrText.toLowerCase();

    // 1. Check specific flagship card skins by keyword first (highest specificity)
    for (final design in designs) {
      for (final kw in design.keywords) {
        if (lower.contains(kw)) {
          return BankDetection(
            bank: bankById(design.bankId),
            design: design,
            network: network,
          );
        }
      }
    }

    // 2. Match bank name keywords from OCR text
    for (final bank in banks) {
      if (bank.id == 'generic') continue;
      for (final kw in bank.keywords) {
        if (lower.contains(kw)) {
          return BankDetection(
            bank: bank,
            design: designById(bank.defaultDesignId),
            network: network,
          );
        }
      }
    }

    // 3. Match Indian/global BIN prefixes from card number
    if (cleanDigits.length >= 4) {
      for (final bank in banks) {
        for (final bin in bank.binPrefixes) {
          if (cleanDigits.startsWith(bin)) {
            return BankDetection(
              bank: bank,
              design: designById(bank.defaultDesignId),
              network: network,
            );
          }
        }
      }
    }

    // 4. Amex network always maps cleanly to American Express
    if (network == CardNetwork.amex) {
      final amex = bankById('amex');
      return BankDetection(
        bank: amex,
        design: designById(amex.defaultDesignId),
        network: network,
      );
    }

    final generic = bankById('generic');
    return BankDetection(
      bank: generic,
      design: designById(generic.defaultDesignId),
      network: network,
    );
  }
}
