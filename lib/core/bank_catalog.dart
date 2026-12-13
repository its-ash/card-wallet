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
    this.imageAsset,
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
  final String? imageAsset;
  final bool darkText;
  final List<String> keywords;
  final String tierLabel;
  final bool metallic;

  bool get hasArtwork => imageAsset != null;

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
      defaultDesignId: 'hdfc_millennia',
      keywords: [
        'hdfc', 'regalia', 'infinia', 'diners club black', 'moneyback',
        'tata neu', 'neucard', 'swiggy', 'pixel play', 'pixel go', 'freedom',
        'marriott bonvoy', '6e rewards', 'bizblack',
      ],
      binPrefixes: [
        '437551', '409907', '412904', '434676', '485498', '489377',
        '524178', '532702', '552260', '652150', '652151',
      ],
    ),
    BankInfo(
      id: 'sbi',
      name: 'SBI Card',
      shortName: 'SBI',
      logoAsset: 'assets/logos/sbi.svg',
      defaultDesignId: 'sbi_cashback',
      keywords: [
        'sbi', 'state bank', 'simplyclick', 'simplysave', 'sbi cashback',
        'sbi elite', 'sbi prime', 'bpcl', 'octane', 'sbi pulse', 'aurum',
        'yono', 'reliance sbi', 'air india sbi', 'irctc sbi',
      ],
      binPrefixes: [
        '437748', '459150', '472642', '472643', '517636',
        '526419', '607094', '652198', '652202', '652463',
      ],
    ),
    BankInfo(
      id: 'icici',
      name: 'ICICI Bank',
      shortName: 'ICICI BANK',
      logoAsset: 'assets/logos/icici.svg',
      defaultDesignId: 'icici_amazon',
      keywords: [
        'icici', 'amazon pay', 'sapphiro', 'rubyx', 'emeralde',
        'coral', 'platinum chip', 'makemytrip icici', 'hpcl super saver',
        'adani one', 'times black',
      ],
      binPrefixes: [
        '402925', '431581', '437551', '447747', '457952',
        '524368', '541990', '607440', '652168',
      ],
    ),
    BankInfo(
      id: 'axis',
      name: 'Axis Bank',
      shortName: 'AXIS BANK',
      logoAsset: 'assets/logos/axis.svg',
      defaultDesignId: 'axis_flipkart',
      keywords: [
        'axis', 'magnus', 'atlas', 'flipkart', 'axis ace', 'airtel',
        'my zone', 'myzone', 'axis neo', 'axis reserve', 'axis select',
        'axis rewards', 'axis privilege', 'primus', 'fibe axis',
        'axis vistara', 'burgundy', 'axis horizon',
      ],
      binPrefixes: [
        '403018', '421623', '451457', '462995', '512652',
        '524148', '549752', '652175',
      ],
    ),
    BankInfo(
      id: 'kotak',
      name: 'Kotak Mahindra',
      shortName: 'KOTAK',
      logoAsset: 'assets/logos/kotak.svg',
      defaultDesignId: 'kotak_crimson',
      keywords: [
        'kotak', '811', 'mahindra', 'white reserve', 'zen signature',
        'league platinum', 'royale signature', 'myntra kotak', 'ka-ching',
        'mojo', 'solitaire',
      ],
      binPrefixes: ['416021', '428305', '468806', '519619', '524189', '652223'],
    ),
    BankInfo(
      id: 'idfc',
      name: 'IDFC FIRST Bank',
      shortName: 'IDFC FIRST',
      logoAsset: 'assets/logos/idfc.svg',
      defaultDesignId: 'idfc_millennia',
      keywords: [
        'idfc', 'first wealth', 'first select', 'first millennia',
        'first classic', 'first wow', 'mayura', 'ashva', 'swyp',
        'first power', 'power+', 'club vistara idfc',
      ],
      binPrefixes: ['406584', '437525', '461790', '512264', '652459'],
    ),
    BankInfo(
      id: 'indusind',
      name: 'IndusInd Bank',
      shortName: 'INDUSIND',
      logoAsset: 'assets/logos/indusind.svg',
      defaultDesignId: 'indusind_wine',
      keywords: [
        'indusind', 'legend', 'pinnacle', 'eazydiner', 'tiger',
        'aura edge', 'indulge', 'indusind duo', 'solitaire', 'celesta',
      ],
      binPrefixes: ['414767', '434168', '459656', '514834', '545921'],
    ),
    BankInfo(
      id: 'amex',
      name: 'American Express',
      shortName: 'AMEX',
      logoAsset: 'assets/logos/amex.svg',
      defaultDesignId: 'amex_platinum',
      keywords: [
        'american express', 'amex', 'membership rewards', 'mrcc',
        'smartearn', 'platinum travel', 'platinum reserve', 'centurion',
      ],
      binPrefixes: ['3747', '3769', '3770', '34'],
    ),
    BankInfo(
      id: 'onecard',
      name: 'OneCard',
      shortName: 'ONECARD',
      logoAsset: 'assets/logos/onecard.svg',
      defaultDesignId: 'onecard_metal',
      keywords: ['onecard', 'one card', 'fpl technologies'],
      binPrefixes: ['416646', '429368'],
    ),
    BankInfo(
      id: 'yes',
      name: 'YES Bank',
      shortName: 'YES BANK',
      logoAsset: 'assets/logos/yes.svg',
      defaultDesignId: 'yes_royal',
      keywords: ['yes bank', 'yes first', 'kiwi', 'marquee', 'prosperity', 'reserv', 'klick'],
      binPrefixes: ['401760', '462247', '519612', '652242'],
    ),
    BankInfo(
      id: 'rbl',
      name: 'RBL Bank',
      shortName: 'RBL BANK',
      logoAsset: 'assets/logos/rbl.svg',
      defaultDesignId: 'rbl_indigo',
      keywords: ['rbl', 'shoprite', 'world safari', 'insignia', 'xtra', 'platinum maxima', 'rbl play'],
      binPrefixes: ['411773', '512961', '541880'],
    ),
    BankInfo(
      id: 'au',
      name: 'AU Small Finance',
      shortName: 'AU BANK',
      logoAsset: 'assets/logos/au.svg',
      defaultDesignId: 'au_ixigo',
      keywords: [
        'au small finance', 'au bank', 'ixigo', 'altura', 'zenith',
        'vetta', 'au lit', 'swipeup', 'spont',
      ],
      binPrefixes: ['404850', '465726', '652451'],
    ),
    BankInfo(
      id: 'federal',
      name: 'Federal Bank',
      shortName: 'FEDERAL',
      logoAsset: 'assets/logos/federal.svg',
      defaultDesignId: 'federal_scapia',
      keywords: ['federal bank', 'scapia', 'celesta', 'imperio', 'signet', 'fi money', 'jupiter', 'edge+'],
      binPrefixes: ['412196', '434401', '459180', '652490'],
    ),
    BankInfo(
      id: 'bob',
      name: 'Bank of Baroda',
      shortName: 'BOBCARD',
      logoAsset: 'assets/logos/bob.svg',
      defaultDesignId: 'bob_eterna',
      keywords: [
        'bank of baroda', 'bobcard', 'bob financial', 'eterna',
        'bob premier', 'bob easy', 'bob select', 'snapdeal bob',
        'bob tiara', 'bob irctc', 'bob one',
      ],
      binPrefixes: ['421434', '512862', '606985', '652180'],
    ),
    BankInfo(
      id: 'pnb',
      name: 'Punjab National Bank',
      shortName: 'PNB',
      logoAsset: 'assets/logos/pnb.svg',
      defaultDesignId: 'pnb_rupay_select',
      keywords: ['punjab national', 'pnb', 'pnb select', 'pnb rupay'],
      binPrefixes: ['405295', '508532', '607027', '652859'],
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
      defaultDesignId: 'union_rupay_select',
      keywords: ['union bank', 'union rupay', 'union select'],
      binPrefixes: ['402022', '607165', '652856'],
    ),
    BankInfo(
      id: 'hsbc',
      name: 'HSBC',
      shortName: 'HSBC',
      logoAsset: 'assets/logos/hsbc.svg',
      defaultDesignId: 'hsbc_slate',
      keywords: ['hsbc', 'live+', 'travelone', 'hsbc premier'],
      binPrefixes: ['403766', '428622', '512618'],
    ),
    BankInfo(
      id: 'sc',
      name: 'Standard Chartered',
      shortName: 'STD CHARTERED',
      logoAsset: 'assets/logos/sc.svg',
      defaultDesignId: 'sc_emerald',
      keywords: [
        'standard chartered', 'stanchart', 'sc ultimate', 'easemytrip',
        'digismart', 'super value titanium', 'sc smart',
      ],
      binPrefixes: ['403011', '421611', '549750', '544438'],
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
    // ── HDFC Bank (15 HQ real card faces + Classic) ────────────────────────
    CardDesign(
      id: 'hdfc_regalia',
      bankId: 'hdfc',
      name: 'Regalia Gold',
      imageAsset: 'assets/cards/hdfc_regalia.webp',
      gradient: [Color(0xFF28190E), Color(0xFFD6A848)],
      accent: Color(0xFFE5B94E),
      keywords: ['regalia gold', 'regalia'],
      tierLabel: 'Regalia Gold',
      metallic: true,
    ),
    CardDesign(
      id: 'hdfc_regalia_classic',
      bankId: 'hdfc',
      name: 'HDFC Regalia',
      imageAsset: 'assets/cards/hdfc_regalia_classic.webp',
      gradient: [Color(0xFF1A140A), Color(0xFF8C6E2E)],
      accent: Color(0xFFD4AF37),
      keywords: ['regalia classic', 'hdfc regalia'],
      tierLabel: 'Regalia',
      metallic: true,
    ),
    CardDesign(
      id: 'hdfc_infinia',
      bankId: 'hdfc',
      name: 'Infinia Metal',
      imageAsset: 'assets/cards/hdfc_infinia.webp',
      gradient: [Color(0xFF0A1628), Color(0xFF1C3D6E)],
      accent: Color(0xFF93C5FD),
      keywords: ['infinia', 'infinia metal'],
      tierLabel: 'Infinia',
      metallic: true,
    ),
    CardDesign(
      id: 'hdfc_dcb_metal',
      bankId: 'hdfc',
      name: 'Diners Club Metal',
      imageAsset: 'assets/cards/hdfc_dcb_metal.webp',
      gradient: [Color(0xFF111216), Color(0xFF2B2D35)],
      accent: Color(0xFFD4D4D8),
      keywords: ['diners club metal', 'diners club black metal', 'dcb metal'],
      tierLabel: 'DCB Metal',
      metallic: true,
    ),
    CardDesign(
      id: 'hdfc_dcb',
      bankId: 'hdfc',
      name: 'Diners Club Black',
      imageAsset: 'assets/cards/hdfc_dcb.webp',
      gradient: [Color(0xFF17181C), Color(0xFF343741)],
      accent: Color(0xFFE4E4E7),
      keywords: ['diners club black', 'diners', 'dcb'],
      tierLabel: 'Diners Black',
      metallic: true,
    ),
    CardDesign(
      id: 'hdfc_millennia',
      bankId: 'hdfc',
      name: 'HDFC Millennia',
      imageAsset: 'assets/cards/hdfc_millennia.webp',
      gradient: [Color(0xFF0F264C), Color(0xFF1A4B84)],
      accent: Color(0xFF56CCF2),
      keywords: ['millennia'],
      tierLabel: 'Millennia',
    ),
    CardDesign(
      id: 'hdfc_swiggy',
      bankId: 'hdfc',
      name: 'Swiggy HDFC',
      imageAsset: 'assets/cards/hdfc_swiggy.webp',
      gradient: [Color(0xFFFC8019), Color(0xFFE23744)],
      accent: Color(0xFFFFD166),
      keywords: ['swiggy'],
      tierLabel: 'Swiggy',
    ),
    CardDesign(
      id: 'hdfc_tataneu',
      bankId: 'hdfc',
      name: 'Tata Neu Infinity',
      imageAsset: 'assets/cards/hdfc_tataneu.webp',
      gradient: [Color(0xFF2C134F), Color(0xFF7B2CBF)],
      accent: Color(0xFFE0AAFF),
      keywords: ['tata neu', 'neucard', 'neu infinity', 'neu plus'],
      tierLabel: 'Tata Neu',
    ),
    CardDesign(
      id: 'hdfc_moneyback',
      bankId: 'hdfc',
      name: 'MoneyBack+',
      imageAsset: 'assets/cards/hdfc_moneyback.webp',
      gradient: [Color(0xFF0099DB), Color(0xFF005B9F)],
      accent: Color(0xFFEF4444),
      keywords: ['moneyback+', 'moneyback plus', 'money back plus'],
      tierLabel: 'MoneyBack+',
    ),
    CardDesign(
      id: 'hdfc_moneyback_classic',
      bankId: 'hdfc',
      name: 'HDFC MoneyBack',
      imageAsset: 'assets/cards/hdfc_moneyback_classic.webp',
      gradient: [Color(0xFF3B82F6), Color(0xFF1D4ED8)],
      accent: Color(0xFFBFDBFE),
      keywords: ['moneyback', 'money back'],
      tierLabel: 'MoneyBack',
    ),
    CardDesign(
      id: 'hdfc_marriott',
      bankId: 'hdfc',
      name: 'Marriott Bonvoy',
      imageAsset: 'assets/cards/hdfc_marriott.webp',
      gradient: [Color(0xFF0D0E12), Color(0xFF23252C)],
      accent: Color(0xFFD4AF37),
      keywords: ['marriott', 'bonvoy'],
      tierLabel: 'Bonvoy',
      metallic: true,
    ),
    CardDesign(
      id: 'hdfc_indigo_6e',
      bankId: 'hdfc',
      name: '6E Rewards IndiGo',
      imageAsset: 'assets/cards/hdfc_indigo_6e.webp',
      gradient: [Color(0xFF38BDF8), Color(0xFF0284C7)],
      accent: Color(0xFFFFFFFF),
      keywords: ['6e rewards', 'indigo hdfc', 'ka-ching hdfc'],
      tierLabel: '6E IndiGo',
    ),
    CardDesign(
      id: 'hdfc_pixel',
      bankId: 'hdfc',
      name: 'HDFC Pixel Play',
      imageAsset: 'assets/cards/hdfc_pixel.webp',
      gradient: [Color(0xFF00B4D8), Color(0xFF0077B6)],
      accent: Color(0xFF90E0EF),
      keywords: ['pixel', 'pixel play', 'pixel go'],
      tierLabel: 'Pixel',
    ),
    CardDesign(
      id: 'hdfc_indianoil',
      bankId: 'hdfc',
      name: 'IndianOil HDFC',
      imageAsset: 'assets/cards/hdfc_indianoil.webp',
      gradient: [Color(0xFFD97706), Color(0xFF1D4ED8)],
      accent: Color(0xFFFDE68A),
      keywords: ['indianoil', 'indian oil'],
      tierLabel: 'IndianOil',
    ),
    CardDesign(
      id: 'hdfc_rupay',
      bankId: 'hdfc',
      name: 'HDFC UPI RuPay',
      imageAsset: 'assets/cards/hdfc_rupay.webp',
      gradient: [Color(0xFF1E1B4B), Color(0xFF4C1D95)],
      accent: Color(0xFFF43F5E),
      keywords: ['upi rupay', 'biz rupay'],
      tierLabel: 'UPI RuPay',
    ),
    CardDesign(
      id: 'hdfc_classic',
      bankId: 'hdfc',
      name: 'HDFC Navy',
      gradient: [Color(0xFF003B73), Color(0xFF0A1D3B)],
      accent: Color(0xFFED232A),
      tierLabel: 'Classic',
    ),

    // ── SBI Card (11 HQ real card faces + Classic) ─────────────────────────
    CardDesign(
      id: 'sbi_cashback',
      bankId: 'sbi',
      name: 'SBI Cashback',
      imageAsset: 'assets/cards/sbi_cashback.webp',
      gradient: [Color(0xFF4C1D95), Color(0xFF312E81)],
      accent: Color(0xFFFACC15),
      keywords: ['cashback', 'cashbck'],
      tierLabel: 'Cashback',
    ),
    CardDesign(
      id: 'sbi_simplyclick',
      bankId: 'sbi',
      name: 'SimplyCLICK',
      imageAsset: 'assets/cards/sbi_simplyclick.webp',
      gradient: [Color(0xFF064E3B), Color(0xFF065F46)],
      accent: Color(0xFF6EE7B7),
      keywords: ['simplyclick', 'simply click'],
      tierLabel: 'SimplyCLICK',
    ),
    CardDesign(
      id: 'sbi_simplysave',
      bankId: 'sbi',
      name: 'SimplySAVE',
      imageAsset: 'assets/cards/sbi_simplysave.webp',
      gradient: [Color(0xFF0369A1), Color(0xFF0F172A)],
      accent: Color(0xFF38BDF8),
      keywords: ['simplysave', 'simply save'],
      tierLabel: 'SimplySAVE',
    ),
    CardDesign(
      id: 'sbi_elite',
      bankId: 'sbi',
      name: 'SBI ELITE',
      imageAsset: 'assets/cards/sbi_elite.webp',
      gradient: [Color(0xFF18181B), Color(0xFF3F3F46)],
      accent: Color(0xFFE4E4E7),
      keywords: ['elite', 'sbi elite'],
      tierLabel: 'ELITE',
      metallic: true,
    ),
    CardDesign(
      id: 'sbi_prime',
      bankId: 'sbi',
      name: 'SBI PRIME',
      imageAsset: 'assets/cards/sbi_prime.webp',
      gradient: [Color(0xFF1E293B), Color(0xFF0F172A)],
      accent: Color(0xFF38BDF8),
      keywords: ['sbi prime', 'prime'],
      tierLabel: 'PRIME',
      metallic: true,
    ),
    CardDesign(
      id: 'sbi_aurum',
      bankId: 'sbi',
      name: 'SBI AURUM',
      imageAsset: 'assets/cards/sbi_aurum.webp',
      gradient: [Color(0xFF141310), Color(0xFF2D2718)],
      accent: Color(0xFFE5B94E),
      keywords: ['aurum'],
      tierLabel: 'AURUM',
      metallic: true,
    ),
    CardDesign(
      id: 'sbi_bpcl',
      bankId: 'sbi',
      name: 'BPCL Octane',
      imageAsset: 'assets/cards/sbi_bpcl.webp',
      gradient: [Color(0xFF0F172A), Color(0xFFB45309)],
      accent: Color(0xFFFACC15),
      keywords: ['bpcl octane', 'octane'],
      tierLabel: 'BPCL Octane',
    ),
    CardDesign(
      id: 'sbi_bpcl_classic',
      bankId: 'sbi',
      name: 'BPCL SBI',
      imageAsset: 'assets/cards/sbi_bpcl_classic.webp',
      gradient: [Color(0xFF0B0E14), Color(0xFF78350F)],
      accent: Color(0xFFF59E0B),
      keywords: ['bpcl'],
      tierLabel: 'BPCL',
    ),
    CardDesign(
      id: 'sbi_air_india',
      bankId: 'sbi',
      name: 'Air India SBI',
      imageAsset: 'assets/cards/sbi_air_india.webp',
      gradient: [Color(0xFF1E3A8A), Color(0xFF0F172A)],
      accent: Color(0xFF60A5FA),
      keywords: ['air india'],
      tierLabel: 'Air India',
    ),
    CardDesign(
      id: 'sbi_reliance_prime',
      bankId: 'sbi',
      name: 'Reliance SBI PRIME',
      imageAsset: 'assets/cards/sbi_reliance_prime.webp',
      gradient: [Color(0xFFD6D3D1), Color(0xFFA8A29E)],
      accent: Color(0xFFD97706),
      darkText: true,
      keywords: ['reliance', 'reliance sbi'],
      tierLabel: 'Reliance',
    ),
    CardDesign(
      id: 'sbi_pulse',
      bankId: 'sbi',
      name: 'SBI Pulse',
      imageAsset: 'assets/cards/sbi_pulse.webp',
      gradient: [Color(0xFF1E1B4B), Color(0xFFDB2777)],
      accent: Color(0xFF38BDF8),
      keywords: ['pulse'],
      tierLabel: 'Pulse',
    ),
    CardDesign(
      id: 'sbi_blue',
      bankId: 'sbi',
      name: 'SBI Blue',
      gradient: [Color(0xFF1D4ED8), Color(0xFF1E3A8A)],
      accent: Color(0xFF38BDF8),
      tierLabel: 'SBI Card',
    ),

    // ── ICICI Bank (10 HQ real card faces) ─────────────────────────────────
    CardDesign(
      id: 'icici_amazon',
      bankId: 'icici',
      name: 'Amazon Pay ICICI',
      imageAsset: 'assets/cards/icici_amazon.webp',
      gradient: [Color(0xFF181A1F), Color(0xFF282D37)],
      accent: Color(0xFFFF9900),
      keywords: ['amazon', 'amazon pay'],
      tierLabel: 'Amazon Pay',
      metallic: true,
    ),
    CardDesign(
      id: 'icici_coral',
      bankId: 'icici',
      name: 'ICICI Coral',
      imageAsset: 'assets/cards/icici_coral.webp',
      gradient: [Color(0xFFB43E1A), Color(0xFF8B1E1E)],
      accent: Color(0xFFF97316),
      keywords: ['coral'],
      tierLabel: 'Coral',
    ),
    CardDesign(
      id: 'icici_sapphiro',
      bankId: 'icici',
      name: 'ICICI Sapphiro',
      imageAsset: 'assets/cards/icici_sapphiro.webp',
      gradient: [Color(0xFF0F296B), Color(0xFF1E40AF)],
      accent: Color(0xFF93C5FD),
      keywords: ['sapphiro'],
      tierLabel: 'Sapphiro',
      metallic: true,
    ),
    CardDesign(
      id: 'icici_rubyx',
      bankId: 'icici',
      name: 'ICICI Rubyx',
      imageAsset: 'assets/cards/icici_rubyx.webp',
      gradient: [Color(0xFF7F1D1D), Color(0xFFB91C1C)],
      accent: Color(0xFFFCA5A5),
      keywords: ['rubyx'],
      tierLabel: 'Rubyx',
    ),
    CardDesign(
      id: 'icici_emeralde',
      bankId: 'icici',
      name: 'ICICI Emeralde',
      imageAsset: 'assets/cards/icici_emeralde.webp',
      gradient: [Color(0xFF064E3B), Color(0xFF047857)],
      accent: Color(0xFF34D399),
      keywords: ['emeralde', 'emerald'],
      tierLabel: 'Emeralde',
      metallic: true,
    ),
    CardDesign(
      id: 'icici_platinum',
      bankId: 'icici',
      name: 'ICICI Platinum Chip',
      imageAsset: 'assets/cards/icici_platinum.webp',
      gradient: [Color(0xFF1F2937), Color(0xFF111827)],
      accent: Color(0xFFE5E7EB),
      keywords: ['platinum chip', 'icici platinum'],
      tierLabel: 'Platinum',
    ),
    CardDesign(
      id: 'icici_makemytrip',
      bankId: 'icici',
      name: 'ICICI MakeMyTrip',
      imageAsset: 'assets/cards/icici_makemytrip.webp',
      gradient: [Color(0xFFDC2626), Color(0xFF991B1B)],
      accent: Color(0xFFFCA5A5),
      keywords: ['makemytrip', 'make my trip', 'mmt'],
      tierLabel: 'MakeMyTrip',
    ),
    CardDesign(
      id: 'icici_hpcl',
      bankId: 'icici',
      name: 'ICICI HPCL Super Saver',
      imageAsset: 'assets/cards/icici_hpcl.webp',
      gradient: [Color(0xFF1E3A8A), Color(0xFF0F766E)],
      accent: Color(0xFFFACC15),
      keywords: ['hpcl', 'super saver', 'supersaver'],
      tierLabel: 'HPCL',
    ),
    CardDesign(
      id: 'icici_adani_signature',
      bankId: 'icici',
      name: 'Adani One Signature',
      imageAsset: 'assets/cards/icici_adani_signature.webp',
      gradient: [Color(0xFF111318), Color(0xFF27272A)],
      accent: Color(0xFFE4E4E7),
      keywords: ['adani one signature', 'adani signature'],
      tierLabel: 'Adani Signature',
      metallic: true,
    ),
    CardDesign(
      id: 'icici_adani_platinum',
      bankId: 'icici',
      name: 'Adani One Platinum',
      imageAsset: 'assets/cards/icici_adani_platinum.webp',
      gradient: [Color(0xFFEA580C), Color(0xFF7C3AED)],
      accent: Color(0xFFFDBA74),
      keywords: ['adani one', 'adani platinum'],
      tierLabel: 'Adani Platinum',
    ),

    // ── Axis Bank (14 HQ real card faces + Burgundy) ───────────────────────
    CardDesign(
      id: 'axis_flipkart',
      bankId: 'axis',
      name: 'Flipkart Axis',
      imageAsset: 'assets/cards/axis_flipkart.webp',
      gradient: [Color(0xFF0B0E17), Color(0xFF1D4ED8)],
      accent: Color(0xFFFFE500),
      keywords: ['flipkart'],
      tierLabel: 'Flipkart',
    ),
    CardDesign(
      id: 'axis_airtel',
      bankId: 'axis',
      name: 'Airtel Axis',
      imageAsset: 'assets/cards/axis_airtel.webp',
      gradient: [Color(0xFF18070A), Color(0xFF991B1B)],
      accent: Color(0xFFEF4444),
      keywords: ['airtel'],
      tierLabel: 'Airtel',
    ),
    CardDesign(
      id: 'axis_ace',
      bankId: 'axis',
      name: 'Axis Ace',
      imageAsset: 'assets/cards/axis_ace.webp',
      gradient: [Color(0xFF1C0C1B), Color(0xFF9D174D)],
      accent: Color(0xFFF472B6),
      keywords: ['ace'],
      tierLabel: 'ACE',
    ),
    CardDesign(
      id: 'axis_atlas',
      bankId: 'axis',
      name: 'Axis Atlas',
      imageAsset: 'assets/cards/axis_atlas.webp',
      gradient: [Color(0xFF111318), Color(0xFF881337)],
      accent: Color(0xFFFDA4AF),
      keywords: ['atlas'],
      tierLabel: 'Atlas',
      metallic: true,
    ),
    CardDesign(
      id: 'axis_magnus',
      bankId: 'axis',
      name: 'Axis Magnus',
      imageAsset: 'assets/cards/axis_magnus.webp',
      gradient: [Color(0xFF1A0A14), Color(0xFF831843)],
      accent: Color(0xFFF472B6),
      keywords: ['magnus'],
      tierLabel: 'Magnus',
      metallic: true,
    ),
    CardDesign(
      id: 'axis_myzone',
      bankId: 'axis',
      name: 'Axis My Zone',
      imageAsset: 'assets/cards/axis_myzone.webp',
      gradient: [Color(0xFF170B12), Color(0xFFBE185D)],
      accent: Color(0xFFF9A8D4),
      keywords: ['my zone', 'myzone'],
      tierLabel: 'My Zone',
    ),
    CardDesign(
      id: 'axis_neo',
      bankId: 'axis',
      name: 'Axis Neo',
      imageAsset: 'assets/cards/axis_neo.webp',
      gradient: [Color(0xFF064E3B), Color(0xFF0F766E)],
      accent: Color(0xFF34D399),
      keywords: ['neo'],
      tierLabel: 'Neo',
    ),
    CardDesign(
      id: 'axis_select',
      bankId: 'axis',
      name: 'Axis Select',
      imageAsset: 'assets/cards/axis_select.webp',
      gradient: [Color(0xFF280A18), Color(0xFF881337)],
      accent: Color(0xFFFBBF24),
      keywords: ['select'],
      tierLabel: 'Select',
    ),
    CardDesign(
      id: 'axis_reserve',
      bankId: 'axis',
      name: 'Axis Reserve',
      imageAsset: 'assets/cards/axis_reserve.webp',
      gradient: [Color(0xFF101114), Color(0xFF3F1D2E)],
      accent: Color(0xFFF472B6),
      keywords: ['reserve'],
      tierLabel: 'Reserve',
      metallic: true,
    ),
    CardDesign(
      id: 'axis_rewards',
      bankId: 'axis',
      name: 'Axis Rewards',
      imageAsset: 'assets/cards/axis_rewards.webp',
      gradient: [Color(0xFF1A0814), Color(0xFF9D174D)],
      accent: Color(0xFFF472B6),
      keywords: ['rewards'],
      tierLabel: 'Rewards',
    ),
    CardDesign(
      id: 'axis_privilege',
      bankId: 'axis',
      name: 'Axis Privilege',
      imageAsset: 'assets/cards/axis_privilege.webp',
      gradient: [Color(0xFF140812), Color(0xFF881337)],
      accent: Color(0xFFFDA4AF),
      keywords: ['privilege'],
      tierLabel: 'Privilege',
    ),
    CardDesign(
      id: 'axis_primus',
      bankId: 'axis',
      name: 'Axis PRIMUS',
      imageAsset: 'assets/cards/axis_primus.webp',
      gradient: [Color(0xFF881337), Color(0xFFBE185D)],
      accent: Color(0xFFFBCFE8),
      keywords: ['primus'],
      tierLabel: 'PRIMUS',
      metallic: true,
    ),
    CardDesign(
      id: 'axis_vistara',
      bankId: 'axis',
      name: 'Axis Vistara',
      imageAsset: 'assets/cards/axis_vistara.webp',
      gradient: [Color(0xFF0C2D57), Color(0xFF1E3A8A)],
      accent: Color(0xFF93C5FD),
      keywords: ['vistara'],
      tierLabel: 'Vistara',
    ),
    CardDesign(
      id: 'axis_fibe',
      bankId: 'axis',
      name: 'Fibe Axis',
      imageAsset: 'assets/cards/axis_fibe.webp',
      gradient: [Color(0xFF0A0A0D), Color(0xFF3B0764)],
      accent: Color(0xFF34D399),
      keywords: ['fibe'],
      tierLabel: 'Fibe',
    ),
    CardDesign(
      id: 'axis_burgundy',
      bankId: 'axis',
      name: 'Axis Burgundy',
      gradient: [Color(0xFF881337), Color(0xFF4C0519)],
      accent: Color(0xFFFDA4AF),
      keywords: ['burgundy'],
      tierLabel: 'Axis Bank',
    ),

    // ── Kotak Mahindra Bank (4 HQ real card faces) ─────────────────────────
    CardDesign(
      id: 'kotak_crimson',
      bankId: 'kotak',
      name: 'Kotak League Platinum',
      imageAsset: 'assets/cards/kotak_crimson.webp',
      gradient: [Color(0xFF111318), Color(0xFF27272A)],
      accent: Color(0xFFEF4444),
      keywords: ['league', 'league platinum'],
      tierLabel: 'League',
    ),
    CardDesign(
      id: 'kotak_royale',
      bankId: 'kotak',
      name: 'Kotak Royale Signature',
      imageAsset: 'assets/cards/kotak_royale.webp',
      gradient: [Color(0xFF1C160C), Color(0xFF45341A)],
      accent: Color(0xFFE5B94E),
      keywords: ['royale', 'royale signature'],
      tierLabel: 'Royale',
      metallic: true,
    ),
    CardDesign(
      id: 'kotak_myntra',
      bankId: 'kotak',
      name: 'Myntra Kotak',
      imageAsset: 'assets/cards/kotak_myntra.webp',
      gradient: [Color(0xFFEC4899), Color(0xFFF97316)],
      accent: Color(0xFFFDE047),
      keywords: ['myntra'],
      tierLabel: 'Myntra',
    ),
    CardDesign(
      id: 'kotak_indigo_6e',
      bankId: 'kotak',
      name: 'Kotak 6E Ka-ching',
      imageAsset: 'assets/cards/kotak_indigo_6e.webp',
      gradient: [Color(0xFFDC2626), Color(0xFF991B1B)],
      accent: Color(0xFFFFFFFF),
      keywords: ['ka-ching', '6e rewards', 'indigo kotak'],
      tierLabel: 'Ka-ching 6E',
    ),

    // ── IDFC FIRST Bank (9 HQ real card faces + Classic Maroon) ────────────
    CardDesign(
      id: 'idfc_millennia',
      bankId: 'idfc',
      name: 'IDFC Millennia',
      imageAsset: 'assets/cards/idfc_millennia.webp',
      gradient: [Color(0xFF881337), Color(0xFF4C0519)],
      accent: Color(0xFFE2C275),
      keywords: ['millennia'],
      tierLabel: 'Millennia',
    ),
    CardDesign(
      id: 'idfc_select',
      bankId: 'idfc',
      name: 'IDFC Select',
      imageAsset: 'assets/cards/idfc_select.webp',
      gradient: [Color(0xFF7B112B), Color(0xFF3E0A18)],
      accent: Color(0xFFE2C275),
      keywords: ['select'],
      tierLabel: 'Select',
    ),
    CardDesign(
      id: 'idfc_wealth',
      bankId: 'idfc',
      name: 'IDFC Wealth',
      imageAsset: 'assets/cards/idfc_wealth.webp',
      gradient: [Color(0xFF111216), Color(0xFF27272A)],
      accent: Color(0xFFE5E7EB),
      keywords: ['wealth'],
      tierLabel: 'Wealth',
      metallic: true,
    ),
    CardDesign(
      id: 'idfc_mayura',
      bankId: 'idfc',
      name: 'IDFC Mayura',
      imageAsset: 'assets/cards/idfc_mayura.webp',
      gradient: [Color(0xFF141526), Color(0xFF2B2D4E)],
      accent: Color(0xFFE5C158),
      keywords: ['mayura', 'ashva'],
      tierLabel: 'Mayura',
      metallic: true,
    ),
    CardDesign(
      id: 'idfc_classic',
      bankId: 'idfc',
      name: 'IDFC Classic',
      imageAsset: 'assets/cards/idfc_classic.webp',
      gradient: [Color(0xFF0369A1), Color(0xFF1E3A8A)],
      accent: Color(0xFF7DD3FC),
      keywords: ['classic'],
      tierLabel: 'Classic',
    ),
    CardDesign(
      id: 'idfc_wow',
      bankId: 'idfc',
      name: 'IDFC FIRST WOW!',
      imageAsset: 'assets/cards/idfc_wow.webp',
      gradient: [Color(0xFF7F1D1D), Color(0xFF450A0A)],
      accent: Color(0xFFE5E7EB),
      keywords: ['wow', 'first wow'],
      tierLabel: 'WOW!',
    ),
    CardDesign(
      id: 'idfc_power_plus',
      bankId: 'idfc',
      name: 'HPCL IDFC Power+',
      imageAsset: 'assets/cards/idfc_power_plus.webp',
      gradient: [Color(0xFF09090B), Color(0xFF1F2937)],
      accent: Color(0xFFE5E7EB),
      keywords: ['power+', 'power plus', 'hpcl'],
      tierLabel: 'Power+',
    ),
    CardDesign(
      id: 'idfc_swyp',
      bankId: 'idfc',
      name: 'IDFC FIRST SWYP',
      imageAsset: 'assets/cards/idfc_swyp.webp',
      gradient: [Color(0xFFF59E0B), Color(0xFF0284C7)],
      accent: Color(0xFFFFFFFF),
      keywords: ['swyp'],
      tierLabel: 'SWYP',
    ),
    CardDesign(
      id: 'idfc_vistara',
      bankId: 'idfc',
      name: 'Club Vistara IDFC',
      imageAsset: 'assets/cards/idfc_vistara.webp',
      gradient: [Color(0xFF0C0A14), Color(0xFF2E1065)],
      accent: Color(0xFFE2C275),
      keywords: ['vistara', 'club vistara'],
      tierLabel: 'Vistara',
    ),
    CardDesign(
      id: 'idfc_maroon',
      bankId: 'idfc',
      name: 'IDFC FIRST',
      gradient: [Color(0xFF7B112B), Color(0xFF3E0A18)],
      accent: Color(0xFFE2C275),
      tierLabel: 'FIRST',
    ),

    // ── IndusInd Bank (6 HQ real card faces) ───────────────────────────────
    CardDesign(
      id: 'indusind_wine',
      bankId: 'indusind',
      name: 'IndusInd Legend',
      imageAsset: 'assets/cards/indusind_wine.webp',
      gradient: [Color(0xFF18181B), Color(0xFF3F3F46)],
      accent: Color(0xFFE4E4E7),
      keywords: ['legend'],
      tierLabel: 'Legend',
      metallic: true,
    ),
    CardDesign(
      id: 'indusind_eazydiner',
      bankId: 'indusind',
      name: 'IndusInd EazyDiner',
      imageAsset: 'assets/cards/indusind_eazydiner.webp',
      gradient: [Color(0xFFEA580C), Color(0xFFC2410C)],
      accent: Color(0xFFFDE047),
      keywords: ['eazydiner', 'eazy diner'],
      tierLabel: 'EazyDiner',
    ),
    CardDesign(
      id: 'indusind_indulge',
      bankId: 'indusind',
      name: 'IndusInd Indulge',
      imageAsset: 'assets/cards/indusind_indulge.webp',
      gradient: [Color(0xFF111216), Color(0xFF2B2418)],
      accent: Color(0xFFE5B94E),
      keywords: ['indulge'],
      tierLabel: 'Indulge',
      metallic: true,
    ),
    CardDesign(
      id: 'indusind_duo',
      bankId: 'indusind',
      name: 'IndusInd Duo',
      imageAsset: 'assets/cards/indusind_duo.webp',
      gradient: [Color(0xFF7F1D1D), Color(0xFF1E293B)],
      accent: Color(0xFFFCA5A5),
      keywords: ['duo'],
      tierLabel: 'Duo',
    ),
    CardDesign(
      id: 'indusind_solitaire',
      bankId: 'indusind',
      name: 'IndusInd Solitaire',
      imageAsset: 'assets/cards/indusind_solitaire.webp',
      gradient: [Color(0xFF9CA3AF), Color(0xFF6B7280)],
      accent: Color(0xFFFFFFFF),
      keywords: ['solitaire', 'pinnacle', 'celesta'],
      tierLabel: 'Solitaire',
      metallic: true,
    ),
    CardDesign(
      id: 'indusind_platinum',
      bankId: 'indusind',
      name: 'IndusInd Platinum',
      imageAsset: 'assets/cards/indusind_platinum.webp',
      gradient: [Color(0xFF1F2937), Color(0xFF111827)],
      accent: Color(0xFFE5E7EB),
      keywords: ['platinum', 'aura', 'tiger'],
      tierLabel: 'Platinum',
    ),

    // ── American Express (6 HQ real card faces) ────────────────────────────
    CardDesign(
      id: 'amex_platinum',
      bankId: 'amex',
      name: 'Amex Platinum Travel',
      imageAsset: 'assets/cards/amex_platinum.webp',
      gradient: [Color(0xFFD6DAE0), Color(0xFF9EA6B2)],
      accent: Color(0xFF1E293B),
      darkText: true,
      keywords: ['platinum travel'],
      tierLabel: 'PLATINUM TRAVEL',
      metallic: true,
    ),
    CardDesign(
      id: 'amex_platinum_charge',
      bankId: 'amex',
      name: 'Amex Platinum Metal',
      imageAsset: 'assets/cards/amex_platinum_charge.webp',
      gradient: [Color(0xFFE2E8F0), Color(0xFF94A3B8)],
      accent: Color(0xFF0F172A),
      darkText: true,
      keywords: ['platinum charge', 'platinum metal', 'platinum'],
      tierLabel: 'PLATINUM',
      metallic: true,
    ),
    CardDesign(
      id: 'amex_platinum_reserve',
      bankId: 'amex',
      name: 'Amex Platinum Reserve',
      imageAsset: 'assets/cards/amex_platinum_reserve.webp',
      gradient: [Color(0xFF475569), Color(0xFF1E293B)],
      accent: Color(0xFFE2E8F0),
      keywords: ['platinum reserve', 'reserve'],
      tierLabel: 'RESERVE',
      metallic: true,
    ),
    CardDesign(
      id: 'amex_gold',
      bankId: 'amex',
      name: 'Amex Gold Charge',
      imageAsset: 'assets/cards/amex_gold.webp',
      gradient: [Color(0xFFD8B268), Color(0xFFA87C32)],
      accent: Color(0xFF291D0A),
      darkText: true,
      keywords: ['gold', 'gold charge'],
      tierLabel: 'GOLD',
      metallic: true,
    ),
    CardDesign(
      id: 'amex_mrcc',
      bankId: 'amex',
      name: 'Amex Membership Rewards',
      imageAsset: 'assets/cards/amex_mrcc.webp',
      gradient: [Color(0xFFE2C98A), Color(0xFFB5944D)],
      accent: Color(0xFF1F1707),
      darkText: true,
      keywords: ['membership rewards', 'mrcc'],
      tierLabel: 'MRCC',
      metallic: true,
    ),
    CardDesign(
      id: 'amex_blue',
      bankId: 'amex',
      name: 'Amex SmartEarn',
      imageAsset: 'assets/cards/amex_blue.webp',
      gradient: [Color(0xFF006FCF), Color(0xFF003B73)],
      accent: Color(0xFF7DD3FC),
      keywords: ['smartearn', 'smart earn'],
      tierLabel: 'SMARTEARN',
    ),

    // ── OneCard (1 HQ real card face) ──────────────────────────────────────
    CardDesign(
      id: 'onecard_metal',
      bankId: 'onecard',
      name: 'OneCard Metal',
      imageAsset: 'assets/cards/onecard_metal.webp',
      gradient: [Color(0xFF121316), Color(0xFF25282E)],
      accent: Color(0xFFD4D4D8),
      keywords: ['onecard', 'one card'],
      tierLabel: 'METAL',
      metallic: true,
    ),

    // ── YES Bank (3 HQ real card faces) ────────────────────────────────────
    CardDesign(
      id: 'yes_royal',
      bankId: 'yes',
      name: 'YES Marquee',
      imageAsset: 'assets/cards/yes_royal.webp',
      gradient: [Color(0xFF111318), Color(0xFF27272A)],
      accent: Color(0xFFEF4444),
      keywords: ['marquee', 'yes first', 'reserv'],
      tierLabel: 'Marquee',
      metallic: true,
    ),
    CardDesign(
      id: 'yes_prosperity',
      bankId: 'yes',
      name: 'YES Prosperity Rewards+',
      imageAsset: 'assets/cards/yes_prosperity.webp',
      gradient: [Color(0xFF0284C7), Color(0xFF1E3A8A)],
      accent: Color(0xFF7DD3FC),
      keywords: ['prosperity', 'rewards plus', 'yes rewards'],
      tierLabel: 'Prosperity',
    ),
    CardDesign(
      id: 'yes_kiwi',
      bankId: 'yes',
      name: 'YES Kiwi RuPay',
      imageAsset: 'assets/cards/yes_kiwi.webp',
      gradient: [Color(0xFF84CC16), Color(0xFF4D7C0F)],
      accent: Color(0xFF0F172A),
      darkText: true,
      keywords: ['kiwi', 'klick'],
      tierLabel: 'Kiwi',
    ),

    // ── RBL Bank (4 HQ real card faces) ────────────────────────────────────
    CardDesign(
      id: 'rbl_indigo',
      bankId: 'rbl',
      name: 'RBL World Safari',
      imageAsset: 'assets/cards/rbl_indigo.webp',
      gradient: [Color(0xFF1E293B), Color(0xFF0F172A)],
      accent: Color(0xFFEF4444),
      keywords: ['world safari', 'safari'],
      tierLabel: 'World Safari',
    ),
    CardDesign(
      id: 'rbl_xtra',
      bankId: 'rbl',
      name: 'RBL IndianOil XTRA',
      imageAsset: 'assets/cards/rbl_xtra.webp',
      gradient: [Color(0xFF991B1B), Color(0xFF1E3A8A)],
      accent: Color(0xFFFACC15),
      keywords: ['xtra', 'indianoil', 'indian oil'],
      tierLabel: 'XTRA',
    ),
    CardDesign(
      id: 'rbl_maxima',
      bankId: 'rbl',
      name: 'RBL Platinum Maxima',
      imageAsset: 'assets/cards/rbl_maxima.webp',
      gradient: [Color(0xFF292524), Color(0xFF78350F)],
      accent: Color(0xFFFBBF24),
      keywords: ['maxima', 'platinum maxima'],
      tierLabel: 'Maxima',
    ),
    CardDesign(
      id: 'rbl_shoprite',
      bankId: 'rbl',
      name: 'RBL ShopRite',
      imageAsset: 'assets/cards/rbl_shoprite.webp',
      gradient: [Color(0xFF1E3A8A), Color(0xFF4C1D95)],
      accent: Color(0xFF93C5FD),
      keywords: ['shoprite', 'shop rite'],
      tierLabel: 'ShopRite',
    ),

    // ── AU Small Finance Bank (7 HQ real card faces — all upright!) ────────
    CardDesign(
      id: 'au_ixigo',
      bankId: 'au',
      name: 'ixigo AU',
      imageAsset: 'assets/cards/au_ixigo.webp',
      gradient: [Color(0xFF111318), Color(0xFF27272A)],
      accent: Color(0xFFFB923C),
      keywords: ['ixigo'],
      tierLabel: 'ixigo',
    ),
    CardDesign(
      id: 'au_zenith_plus',
      bankId: 'au',
      name: 'AU Zenith+',
      imageAsset: 'assets/cards/au_zenith_plus.webp',
      gradient: [Color(0xFF0C221B), Color(0xFF1B4332)],
      accent: Color(0xFFD4AF37),
      keywords: ['zenith+', 'zenith plus'],
      tierLabel: 'Zenith+',
      metallic: true,
    ),
    CardDesign(
      id: 'au_zenith',
      bankId: 'au',
      name: 'AU Zenith',
      imageAsset: 'assets/cards/au_zenith.webp',
      gradient: [Color(0xFF065F46), Color(0xFF047857)],
      accent: Color(0xFF6EE7B7),
      keywords: ['zenith'],
      tierLabel: 'Zenith',
    ),
    CardDesign(
      id: 'au_vetta',
      bankId: 'au',
      name: 'AU Vetta',
      imageAsset: 'assets/cards/au_vetta.webp',
      gradient: [Color(0xFF991B1B), Color(0xFFDC2626)],
      accent: Color(0xFFFCA5A5),
      keywords: ['vetta'],
      tierLabel: 'Vetta',
    ),
    CardDesign(
      id: 'au_purple',
      bankId: 'au',
      name: 'AU Altura+',
      imageAsset: 'assets/cards/au_purple.webp',
      gradient: [Color(0xFF1D4ED8), Color(0xFF1E3A8A)],
      accent: Color(0xFFFB923C),
      keywords: ['altura+', 'altura plus'],
      tierLabel: 'Altura+',
    ),
    CardDesign(
      id: 'au_altura',
      bankId: 'au',
      name: 'AU Altura',
      imageAsset: 'assets/cards/au_altura.webp',
      gradient: [Color(0xFF581C87), Color(0xFFEA580C)],
      accent: Color(0xFFFDBA74),
      keywords: ['altura'],
      tierLabel: 'Altura',
    ),
    CardDesign(
      id: 'au_lit',
      bankId: 'au',
      name: 'AU LIT',
      imageAsset: 'assets/cards/au_lit.webp',
      gradient: [Color(0xFFF8FAFC), Color(0xFFE2E8F0)],
      accent: Color(0xFFEA580C),
      darkText: true,
      keywords: ['lit'],
      tierLabel: 'LIT',
    ),

    // ── Federal Bank / Jupiter (2 HQ real card faces + Cobalt) ─────────────
    CardDesign(
      id: 'federal_scapia',
      bankId: 'federal',
      name: 'Federal Scapia',
      imageAsset: 'assets/cards/federal_scapia.webp',
      gradient: [Color(0xFFDC2626), Color(0xFF111318)],
      accent: Color(0xFFFCA5A5),
      keywords: ['scapia'],
      tierLabel: 'Scapia',
    ),
    CardDesign(
      id: 'federal_jupiter',
      bankId: 'federal',
      name: 'Jupiter Edge+',
      imageAsset: 'assets/cards/federal_jupiter.webp',
      gradient: [Color(0xFFDC2626), Color(0xFF991B1B)],
      accent: Color(0xFFFCA5A5),
      keywords: ['jupiter', 'edge+'],
      tierLabel: 'Edge+',
    ),
    CardDesign(
      id: 'federal_cobalt',
      bankId: 'federal',
      name: 'Federal Cobalt',
      gradient: [Color(0xFF004C97), Color(0xFF00274D)],
      accent: Color(0xFFFACC15),
      tierLabel: 'Federal',
    ),

    // ── Bank of Baroda / BOBCARD (9 ultra-HQ official card faces) ──────────
    CardDesign(
      id: 'bob_eterna',
      bankId: 'bob',
      name: 'BOBCARD Eterna',
      imageAsset: 'assets/cards/bob_eterna.webp',
      gradient: [Color(0xFF0B253A), Color(0xFF0369A1)],
      accent: Color(0xFF38BDF8),
      keywords: ['eterna'],
      tierLabel: 'Eterna',
      metallic: true,
    ),
    CardDesign(
      id: 'bob_premier',
      bankId: 'bob',
      name: 'BOBCARD Premier',
      imageAsset: 'assets/cards/bob_premier.webp',
      gradient: [Color(0xFF7F1D1D), Color(0xFF450A0A)],
      accent: Color(0xFFFCA5A5),
      keywords: ['premier'],
      tierLabel: 'Premier',
    ),
    CardDesign(
      id: 'bob_orange',
      bankId: 'bob',
      name: 'BOBCARD Cashback',
      imageAsset: 'assets/cards/bob_orange.webp',
      gradient: [Color(0xFF18181B), Color(0xFF78350F)],
      accent: Color(0xFFF59E0B),
      keywords: ['bobcard cashback', 'cashback'],
      tierLabel: 'Cashback',
    ),
    CardDesign(
      id: 'bob_select',
      bankId: 'bob',
      name: 'BOBCARD Select',
      imageAsset: 'assets/cards/bob_select.webp',
      gradient: [Color(0xFF18181B), Color(0xFF27272A)],
      accent: Color(0xFFFACC15),
      keywords: ['select'],
      tierLabel: 'Select',
    ),
    CardDesign(
      id: 'bob_easy',
      bankId: 'bob',
      name: 'BOBCARD Easy',
      imageAsset: 'assets/cards/bob_easy.webp',
      gradient: [Color(0xFF1D4ED8), Color(0xFF0284C7)],
      accent: Color(0xFFBAE6FD),
      keywords: ['easy'],
      tierLabel: 'Easy',
    ),
    CardDesign(
      id: 'bob_snapdeal',
      bankId: 'bob',
      name: 'Snapdeal BOBCARD',
      imageAsset: 'assets/cards/bob_snapdeal.webp',
      gradient: [Color(0xFFDC2626), Color(0xFFE11D48)],
      accent: Color(0xFFFECDD3),
      keywords: ['snapdeal'],
      tierLabel: 'Snapdeal',
    ),
    CardDesign(
      id: 'bob_irctc',
      bankId: 'bob',
      name: 'IRCTC BOBCARD',
      imageAsset: 'assets/cards/bob_irctc.webp',
      gradient: [Color(0xFF18181B), Color(0xFF15803D)],
      accent: Color(0xFF86EFAC),
      keywords: ['irctc'],
      tierLabel: 'IRCTC',
    ),
    CardDesign(
      id: 'bob_tiara',
      bankId: 'bob',
      name: 'BOBCARD Tiara',
      imageAsset: 'assets/cards/bob_tiara.webp',
      gradient: [Color(0xFF7E22CE), Color(0xFFEC4899)],
      accent: Color(0xFFFDE047),
      keywords: ['tiara'],
      tierLabel: 'Tiara',
    ),
    CardDesign(
      id: 'bob_one',
      bankId: 'bob',
      name: 'BOBCARD One',
      imageAsset: 'assets/cards/bob_one.webp',
      gradient: [Color(0xFF111216), Color(0xFF27272A)],
      accent: Color(0xFFE4E4E7),
      keywords: ['bob one', 'bobcard one'],
      tierLabel: 'One',
      metallic: true,
    ),

    // ── HSBC (3 HQ real card faces) ────────────────────────────────────────
    CardDesign(
      id: 'hsbc_slate',
      bankId: 'hsbc',
      name: 'HSBC Live+',
      imageAsset: 'assets/cards/hsbc_slate.webp',
      gradient: [Color(0xFF991B1B), Color(0xFF1E3A8A)],
      accent: Color(0xFFDB0011),
      keywords: ['live+', 'live plus', 'cashback'],
      tierLabel: 'Live+',
    ),
    CardDesign(
      id: 'hsbc_travelone',
      bankId: 'hsbc',
      name: 'HSBC TravelOne',
      imageAsset: 'assets/cards/hsbc_travelone.webp',
      gradient: [Color(0xFF09090B), Color(0xFF27272A)],
      accent: Color(0xFFDB0011),
      keywords: ['travelone', 'travel one'],
      tierLabel: 'TravelOne',
      metallic: true,
    ),
    CardDesign(
      id: 'hsbc_premier',
      bankId: 'hsbc',
      name: 'HSBC Premier',
      imageAsset: 'assets/cards/hsbc_premier.webp',
      gradient: [Color(0xFF1E1B4B), Color(0xFF581C87)],
      accent: Color(0xFFDB0011),
      keywords: ['premier'],
      tierLabel: 'Premier',
      metallic: true,
    ),

    // ── Standard Chartered (5 HQ real card faces) ──────────────────────────
    CardDesign(
      id: 'sc_emerald',
      bankId: 'sc',
      name: 'SC Ultimate',
      imageAsset: 'assets/cards/sc_emerald.webp',
      gradient: [Color(0xFF18181B), Color(0xFF064E3B)],
      accent: Color(0xFFD4AF37),
      keywords: ['ultimate'],
      tierLabel: 'Ultimate',
      metallic: true,
    ),
    CardDesign(
      id: 'sc_smart',
      bankId: 'sc',
      name: 'SC Smart',
      imageAsset: 'assets/cards/sc_smart.webp',
      gradient: [Color(0xFFE2E8F0), Color(0xFFCBD5E1)],
      accent: Color(0xFF0284C7),
      darkText: true,
      keywords: ['smart'],
      tierLabel: 'Smart',
    ),
    CardDesign(
      id: 'sc_easemytrip',
      bankId: 'sc',
      name: 'SC EaseMyTrip',
      imageAsset: 'assets/cards/sc_easemytrip.webp',
      gradient: [Color(0xFF0284C7), Color(0xFF0369A1)],
      accent: Color(0xFFBAE6FD),
      keywords: ['easemytrip', 'ease my trip'],
      tierLabel: 'EaseMyTrip',
    ),
    CardDesign(
      id: 'sc_digismart',
      bankId: 'sc',
      name: 'SC DigiSmart',
      imageAsset: 'assets/cards/sc_digismart.webp',
      gradient: [Color(0xFF38BDF8), Color(0xFFE2E8F0)],
      accent: Color(0xFF0284C7),
      darkText: true,
      keywords: ['digismart', 'digi smart'],
      tierLabel: 'DigiSmart',
    ),
    CardDesign(
      id: 'sc_titanium',
      bankId: 'sc',
      name: 'SC Super Value Titanium',
      imageAsset: 'assets/cards/sc_titanium.webp',
      gradient: [Color(0xFF64748B), Color(0xFF334155)],
      accent: Color(0xFFE2E8F0),
      keywords: ['titanium', 'super value'],
      tierLabel: 'Titanium',
    ),

    // ── PSU Banks with Real Card Art (PNB & Union Bank) ────────────────────
    CardDesign(
      id: 'pnb_rupay_select',
      bankId: 'pnb',
      name: 'PNB RuPay Select',
      imageAsset: 'assets/cards/pnb_rupay_select.webp',
      gradient: [Color(0xFF831843), Color(0xFF4A0A26)],
      accent: Color(0xFFFACC15),
      keywords: ['pnb select', 'pnb rupay', 'select'],
      tierLabel: 'RuPay Select',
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
      id: 'union_rupay_select',
      bankId: 'union',
      name: 'Union RuPay Select',
      imageAsset: 'assets/cards/union_rupay_select.webp',
      gradient: [Color(0xFFD6C7A3), Color(0xFFA69060)],
      accent: Color(0xFFB91C1C),
      darkText: true,
      keywords: ['union select', 'union rupay', 'select'],
      tierLabel: 'RuPay Select',
    ),
    CardDesign(
      id: 'union_crimson',
      bankId: 'union',
      name: 'Union Crimson',
      gradient: [Color(0xFFB91C1C), Color(0xFF1E3A8A)],
      accent: Color(0xFFFFFFFF),
      tierLabel: 'Union',
    ),

    // ── Other Banks (vector gradient + bundled SVG logo) ───────────────────
    CardDesign(
      id: 'canara_sky',
      bankId: 'canara',
      name: 'Canara Sky',
      gradient: [Color(0xFF0284C7), Color(0xFF075985)],
      accent: Color(0xFFFACC15),
      tierLabel: 'Canara',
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

    // ── Generic finishes ───────────────────────────────────────────────────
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

  // O(1) lookup tables built lazily once for zero-allocation scroll frames.
  static final Map<String, BankInfo> _banksById = {
    for (final b in banks) b.id: b,
  };

  static final Map<String, CardDesign> _designsById = {
    for (final d in designs) d.id: d,
  };

  static final Map<String, List<CardDesign>> _designsByBank = () {
    final map = <String, List<CardDesign>>{};
    final generic = List<CardDesign>.unmodifiable(
      designs.where((d) => d.bankId == 'generic'),
    );
    for (final b in banks) {
      if (b.id == 'generic') {
        map[b.id] = generic;
      } else {
        map[b.id] = List<CardDesign>.unmodifiable([
          ...designs.where((d) => d.bankId == b.id),
          ...generic,
        ]);
      }
    }
    return map;
  }();

  static final BankInfo _genericBank = _banksById['generic']!;
  static final CardDesign _genericDesign = _designsById['generic_obsidian']!;

  static BankInfo bankById(String id) => _banksById[id] ?? _genericBank;

  static CardDesign designById(String id) => _designsById[id] ?? _genericDesign;

  static List<CardDesign> designsForBank(String bankId) =>
      _designsByBank[bankId] ?? _designsByBank['generic']!;

  /// Auto-detect card network from card digits (IIN / BIN prefix).
  static CardNetwork detectNetwork(String raw) {
    final d = CardItem.digitsOnly(raw);
    if (d.isEmpty) return CardNetwork.unknown;
    if (d.startsWith('34') || d.startsWith('37')) return CardNetwork.amex;
    if (d.startsWith('4')) return CardNetwork.visa;
    if (d.startsWith('508') ||
        d.startsWith('6521') ||
        d.startsWith('6522') ||
        d.startsWith('6524') ||
        d.startsWith('6528') ||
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

  /// Picks the design with the longest matching keyword so specific variants
  /// (e.g. "Regalia Gold", "Zenith+", "BPCL Octane") beat shorter base names.
  static CardDesign? _bestKeywordMatch(
    Iterable<CardDesign> pool,
    String lower,
  ) {
    CardDesign? best;
    var bestLen = 0;
    for (final design in pool) {
      for (final kw in design.keywords) {
        if (kw.length > bestLen && lower.contains(kw)) {
          best = design;
          bestLen = kw.length;
        }
      }
    }
    return best;
  }

  /// Auto-detect bank and specific official card artwork from OCR text and/or BIN digits.
  /// Disambiguates shared variant names (e.g. HDFC Millennia vs IDFC Millennia) using bank match first.
  static BankDetection detectBankAndDesign({
    String ocrText = '',
    String digits = '',
  }) {
    final cleanDigits = CardItem.digitsOnly(digits);
    final network = detectNetwork(cleanDigits);
    final lower = ocrText.toLowerCase();

    // 1. Identify issuer bank first from explicit bank name / keywords or BIN
    BankInfo? matchedBank;
    for (final bank in banks) {
      if (bank.id == 'generic') continue;
      if (lower.contains(bank.shortName.toLowerCase()) ||
          lower.contains(bank.name.toLowerCase())) {
        matchedBank = bank;
        break;
      }
    }
    if (matchedBank == null && cleanDigits.length >= 4) {
      for (final bank in banks) {
        if (bank.binPrefixes.any(cleanDigits.startsWith)) {
          matchedBank = bank;
          break;
        }
      }
    }
    if (matchedBank == null) {
      var bestKwLen = 0;
      for (final bank in banks) {
        if (bank.id == 'generic') continue;
        for (final kw in bank.keywords) {
          if (kw.length > bestKwLen && lower.contains(kw)) {
            matchedBank = bank;
            bestKwLen = kw.length;
          }
        }
      }
    }
    if (matchedBank == null && network == CardNetwork.amex) {
      matchedBank = bankById('amex');
    }

    // 2. If bank is known, match specific card artwork inside that bank first
    if (matchedBank != null) {
      final specific = _bestKeywordMatch(
        designs.where((d) => d.bankId == matchedBank!.id),
        lower,
      );
      return BankDetection(
        bank: matchedBank,
        design: specific ?? designById(matchedBank.defaultDesignId),
        network: network,
      );
    }

    // 3. Fallback: match unique flagship card keywords globally (longest first)
    final globalMatch = _bestKeywordMatch(designs, lower);
    if (globalMatch != null) {
      return BankDetection(
        bank: bankById(globalMatch.bankId),
        design: globalMatch,
        network: network,
      );
    }

    return BankDetection(
      bank: _genericBank,
      design: _genericDesign,
      network: network,
    );
  }
}
