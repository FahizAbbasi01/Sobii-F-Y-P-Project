/// Marketplace catalogue loaded into the on-device backend.
///
/// Products are real models sold in Pakistan. Prices are second-hand asking
/// prices in PKR, set below current new retail prices (ProPakistani,
/// WhatMobile, Mega.pk, PriceOye — checked December 2026) according to the
/// listed condition. Photos are freely licensed images from Wikimedia Commons;
/// authors and licences are listed in assets/products/CREDITS.md.
class CatalogItem {
  const CatalogItem({
    required this.photo,
    required this.category,
    required this.brand,
    required this.model,
    this.storageGb,
    this.color,
    required this.price,
    required this.condition,
    required this.seller,
    required this.title,
    required this.description,
    required this.hoursAgo,
    required this.imeiBody,
    this.dualSim = false,
    this.secondPhoto = false,
    this.previousOwner,
  });

  /// File name (without extension) in assets/products/. `null` = no photo.
  final String? photo;
  final String category; // smartphone | tablet | smartwatch | keypad
  final String brand;
  final String model;
  final int? storageGb;
  final String? color;
  final int price;
  final String condition; // new | like_new | good | fair | poor
  final String seller; // simulated member id
  final String title;
  final String description;
  final int hoursAgo;

  /// First 14 digits of IMEI 1; the Luhn check digit is added automatically.
  final String imeiBody;
  final bool dualSim;

  /// Whether assets/products/<photo>_2.jpg exists.
  final bool secondPhoto;
  final String? previousOwner;

  List<String> get photos => [
        if (photo != null) 'assets/products/$photo.jpg',
        if (photo != null && secondPhoto) 'assets/products/${photo}_2.jpg',
      ];
}

/// Simulated marketplace members: id, email, name, city, phone, member for (days).
const catalogSellers = [
  ('bot_ali', 'ali.raza@devicetrust.pk', 'Ali Raza', 'Lahore', '+923211112222', 300),
  ('bot_sara', 'sara.malik@devicetrust.pk', 'Sara Malik', 'Karachi', '+923331113333', 210),
  ('bot_bilal', 'bilal.ahmed@devicetrust.pk', 'Bilal Ahmed', 'Islamabad', '+923451114444', 180),
  ('bot_usman', 'usman.tariq@devicetrust.pk', 'Usman Tariq', 'Faisalabad', '+923061115555', 90),
  ('bot_ayesha', 'ayesha.siddiqui@devicetrust.pk', 'Ayesha Siddiqui', 'Islamabad', '+923121116666', 260),
  ('bot_omar', 'omar.farooq@devicetrust.pk', 'Omar Farooq', 'Karachi', '+923001117777', 150),
  ('bot_fahad', 'fahad.mehmood@devicetrust.pk', 'Fahad Mehmood', 'Rawalpindi', '+923351118888', 120),
  ('bot_hina', 'hina.shah@devicetrust.pk', 'Hina Shah', 'Peshawar', '+923141119999', 75),
  ('bot_zain', 'zain.abbas@devicetrust.pk', 'Zain Abbas', 'Multan', '+923041110000', 330),
  ('bot_shop', 'sales@hallroadmobiles.pk', 'Hall Road Mobiles', 'Lahore', '+924237110000', 540),
];

const catalog = <CatalogItem>[
  // ------------------------------------------------------------ smartphones
  CatalogItem(photo: 'iphone16promax', secondPhoto: true, category: 'smartphone', brand: 'Apple', model: 'iPhone 16 Pro Max', storageGb: 256, color: 'Desert Titanium',
      price: 465000, condition: 'like_new', seller: 'bot_ali', title: 'iPhone 16 Pro Max 256GB PTA approved',
      description: 'Battery health 98%. Complete box with bill and original cable. Never repaired, always used with a cover.', hoursAgo: 2, imeiBody: '35391511000016'),
  CatalogItem(photo: 'iphone15pro', secondPhoto: true, category: 'smartphone', brand: 'Apple', model: 'iPhone 15 Pro', storageGb: 128, color: 'Blue Titanium',
      price: 279000, condition: 'like_new', seller: 'bot_omar', title: 'iPhone 15 Pro 128GB Blue Titanium',
      description: 'Battery 93%. Glass protector since day one. PTA approved, box available.', hoursAgo: 5, imeiBody: '35391511000024'),
  CatalogItem(photo: 'iphone15', secondPhoto: true, category: 'smartphone', brand: 'Apple', model: 'iPhone 15', storageGb: 128, color: 'Pink',
      price: 205000, condition: 'good', seller: 'bot_ayesha', title: 'iPhone 15 128GB Pink, PTA',
      description: 'Battery 89%. Light scuff on the frame, otherwise perfect. Dynamic Island and USB-C.', hoursAgo: 9, imeiBody: '35391511000032'),
  CatalogItem(photo: 'iphone14pro', secondPhoto: true, category: 'smartphone', brand: 'Apple', model: 'iPhone 14 Pro', storageGb: 128, color: 'Deep Purple',
      price: 215000, condition: 'good', seller: 'bot_ali', title: 'iPhone 14 Pro 128GB PTA approved',
      description: 'Battery health 86%. Box and original cable included. No repairs.', hoursAgo: 14, imeiBody: '35467810234561'),
  CatalogItem(photo: 'iphone13', secondPhoto: true, category: 'smartphone', brand: 'Apple', model: 'iPhone 13', storageGb: 128, color: 'Starlight',
      price: 128000, condition: 'good', seller: 'bot_fahad', title: 'iPhone 13 128GB with box',
      description: 'Battery 85%. Face ID and True Tone working. Complete box.', hoursAgo: 20, imeiBody: '35391511000040'),
  CatalogItem(photo: 'iphone12', secondPhoto: true, category: 'smartphone', brand: 'Apple', model: 'iPhone 12', storageGb: 64, color: 'Blue',
      price: 82000, condition: 'good', seller: 'bot_bilal', title: 'iPhone 12 64GB PTA approved', previousOwner: 'bot_ali',
      description: 'Battery 84%. Face ID working. Original back glass and screen.', hoursAgo: 30, imeiBody: '35304611987650'),
  CatalogItem(photo: 'iphone11', secondPhoto: true, category: 'smartphone', brand: 'Apple', model: 'iPhone 11', storageGb: 64, color: '(PRODUCT)RED',
      price: 66000, condition: 'fair', seller: 'bot_zain', title: 'iPhone 11 64GB Red, PTA',
      description: 'Battery replaced (100%). Small dent on one corner. Everything works.', hoursAgo: 44, imeiBody: '35391511000057'),
  CatalogItem(photo: 'iphonese2022', secondPhoto: true, category: 'smartphone', brand: 'Apple', model: 'iPhone SE (2022)', storageGb: 64, color: '(PRODUCT)RED',
      price: 54000, condition: 'good', seller: 'bot_hina', title: 'iPhone SE 3rd gen 64GB',
      description: 'Compact iPhone with the A15 chip and 5G. Battery 90%, Touch ID works.', hoursAgo: 52, imeiBody: '35391511000065'),
  CatalogItem(photo: 's24ultra', secondPhoto: true, category: 'smartphone', brand: 'Samsung', model: 'Galaxy S24 Ultra', storageGb: 256, color: 'Titanium Gray',
      price: 315000, condition: 'like_new', seller: 'bot_sara', title: 'Galaxy S24 Ultra 12/256 official PTA',
      description: '8 months used. S Pen, box and charger included. Samsung warranty remaining.', hoursAgo: 3, imeiBody: '35290611000011', dualSim: true),
  CatalogItem(photo: 's23ultra', secondPhoto: true, category: 'smartphone', brand: 'Samsung', model: 'Galaxy S23 Ultra', storageGb: 256, color: 'Green',
      price: 205000, condition: 'good', seller: 'bot_shop', title: 'Galaxy S23 Ultra 12/256 dual SIM', previousOwner: 'bot_usman',
      description: 'Checked by our technician. Minor scratch on frame, S Pen works perfectly. 7-day shop warranty.', hoursAgo: 11, imeiBody: '35029611456782', dualSim: true),
  CatalogItem(photo: 's23', secondPhoto: true, category: 'smartphone', brand: 'Samsung', model: 'Galaxy S23', storageGb: 128, color: 'Cream',
      price: 132000, condition: 'good', seller: 'bot_usman', title: 'Galaxy S23 8/128 Cream',
      description: 'Compact flagship. Screen protector since day one. Box available.', hoursAgo: 26, imeiBody: '35290611000029', dualSim: true),
  CatalogItem(photo: 's22', category: 'smartphone', brand: 'Samsung', model: 'Galaxy S22', storageGb: 128, color: 'Pink Gold',
      price: 92000, condition: 'fair', seller: 'bot_omar', title: 'Galaxy S22 128GB Pink Gold',
      description: 'Small crack in the back glass, screen is perfect. Battery backup about a day.', hoursAgo: 60, imeiBody: '35290611000037'),
  CatalogItem(photo: 'a55', secondPhoto: true, category: 'smartphone', brand: 'Samsung', model: 'Galaxy A55 5G', storageGb: 256, color: 'Awesome Navy',
      price: 112000, condition: 'like_new', seller: 'bot_fahad', title: 'Galaxy A55 8/256 under warranty',
      description: '3 months used. Official Samsung warranty. All accessories in the box.', hoursAgo: 7, imeiBody: '35290611000045', dualSim: true),
  CatalogItem(photo: 'a35', secondPhoto: true, category: 'smartphone', brand: 'Samsung', model: 'Galaxy A35 5G', storageGb: 128,
      price: 86000, condition: 'good', seller: 'bot_hina', title: 'Galaxy A35 5G 8/128',
      description: 'Used with a cover, as seen in photos. Charger and box available.', hoursAgo: 34, imeiBody: '35290611000052', dualSim: true),
  CatalogItem(photo: 'a15', secondPhoto: true, category: 'smartphone', brand: 'Samsung', model: 'Galaxy A15', storageGb: 128, color: 'Dark Blue',
      price: 36500, condition: 'good', seller: 'bot_usman', title: 'Galaxy A15 6/128 Dark Blue',
      description: 'Super AMOLED screen, 5000 mAh battery. Light use for one year.', hoursAgo: 48, imeiBody: '35290611000060', dualSim: true),
  CatalogItem(photo: 'a54', secondPhoto: true, category: 'smartphone', brand: 'Samsung', model: 'Galaxy A54 5G', storageGb: 128, color: 'Awesome White',
      price: 72000, condition: 'fair', seller: 'bot_ali', title: 'Galaxy A54 128GB',
      description: 'Back glass has a small crack. Works perfectly.', hoursAgo: 70, imeiBody: '35112233445566'),
  CatalogItem(photo: 'pixel8pro', secondPhoto: true, category: 'smartphone', brand: 'Google', model: 'Pixel 8 Pro', storageGb: 128, color: 'Bay',
      price: 175000, condition: 'like_new', seller: 'bot_bilal', title: 'Pixel 8 Pro 12/128 PTA approved',
      description: 'Used 4 months, box packed accessories. Best camera in this range.', hoursAgo: 12, imeiBody: '35850012000014'),
  CatalogItem(photo: 'pixel8', secondPhoto: true, category: 'smartphone', brand: 'Google', model: 'Pixel 8', storageGb: 128, color: 'Rose',
      price: 128000, condition: 'good', seller: 'bot_ayesha', title: 'Pixel 8 128GB Rose',
      description: 'Original camera, never opened. 7 years of Android updates.', hoursAgo: 40, imeiBody: '35888702113344'),
  CatalogItem(photo: 'pixel7a', category: 'smartphone', brand: 'Google', model: 'Pixel 7a', storageGb: 128, color: 'Snow',
      price: 82000, condition: 'like_new', seller: 'bot_omar', title: 'Pixel 7a with box',
      description: 'Box, cable and SIM tool included. Like new condition.', hoursAgo: 66, imeiBody: '35850012000022'),
  CatalogItem(photo: 'redminote13pro', category: 'smartphone', brand: 'Xiaomi', model: 'Redmi Note 13 Pro', storageGb: 256, color: 'Ocean Teal',
      price: 58000, condition: 'like_new', seller: 'bot_usman', title: 'Redmi Note 13 Pro 8/256 with box',
      description: '200MP camera, under warranty. All accessories available.', hoursAgo: 18, imeiBody: '86915305557712', dualSim: true),
  CatalogItem(photo: 'xiaomi14', secondPhoto: true, category: 'smartphone', brand: 'Xiaomi', model: 'Xiaomi 14', storageGb: 512, color: 'Black',
      price: 185000, condition: 'like_new', seller: 'bot_shop', title: 'Xiaomi 14 12/512 Leica camera',
      description: 'Shop-checked, box packed accessories. 7-day shop warranty.', hoursAgo: 22, imeiBody: '86281206000016', dualSim: true),
  CatalogItem(photo: 'tecnocamon18', category: 'smartphone', brand: 'Tecno', model: 'Camon 18 Premier', storageGb: 256,
      price: 32000, condition: 'fair', seller: 'bot_zain', title: 'Tecno Camon 18 Premier 8/256',
      description: 'Gimbal camera, 60x zoom. Minor scratches, works perfectly.', hoursAgo: 90, imeiBody: '35815214000011', dualSim: true),
  CatalogItem(photo: 'oppoa78', secondPhoto: true, category: 'smartphone', brand: 'OPPO', model: 'A78', storageGb: 128, color: 'Glowing Blue',
      price: 41000, condition: 'good', seller: 'bot_hina', title: 'OPPO A78 8/128 Glowing Blue',
      description: '67W SUPERVOOC charging. One year used, box available.', hoursAgo: 58, imeiBody: '86760205000018', dualSim: true),
  CatalogItem(photo: 'nothing2', secondPhoto: true, category: 'smartphone', brand: 'Nothing', model: 'Phone (2)', storageGb: 256, color: 'Dark Grey',
      price: 112000, condition: 'good', seller: 'bot_sara', title: 'Nothing Phone (2) 12/256',
      description: 'Glyph lights working. Snapdragon 8+ Gen 1. Used with care.', hoursAgo: 36, imeiBody: '35466618000014', dualSim: true),

  CatalogItem(photo: 'infinixnote60pro', category: 'smartphone', brand: 'Infinix', model: 'Note 60 Pro', storageGb: 256,
      price: 82000, condition: 'like_new', seller: 'bot_omar', title: 'Infinix Note 60 Pro 12/256 with box',
      description: 'Two months used. Fast charging, all accessories and Infinix warranty.', hoursAgo: 4, imeiBody: '35226417000013', dualSim: true),
  CatalogItem(photo: 'tecnospark10pro', category: 'smartphone', brand: 'Tecno', model: 'Spark 10 Pro', storageGb: 128, color: 'Pearl White',
      price: 26000, condition: 'good', seller: 'bot_hina', title: 'Tecno Spark 10 Pro 8/128 White',
      description: 'Big 6.8-inch screen, 32MP selfie camera. Charger included.', hoursAgo: 84, imeiBody: '35815214000029', dualSim: true),
  CatalogItem(photo: 'vivox200pro', category: 'smartphone', brand: 'vivo', model: 'X200 Pro', storageGb: 512,
      price: 255000, condition: 'like_new', seller: 'bot_sara', title: 'vivo X200 Pro 16/512 ZEISS camera',
      description: '200MP ZEISS telephoto camera. Box packed accessories, used one month.', hoursAgo: 6, imeiBody: '86972305000016', dualSim: true),
  CatalogItem(photo: 'realmegtneo3', secondPhoto: true, category: 'smartphone', brand: 'realme', model: 'GT Neo 3', storageGb: 256, color: 'Asphalt Black',
      price: 58000, condition: 'good', seller: 'bot_usman', title: 'realme GT Neo 3 12/256 150W',
      description: '150W charging - full in 15 minutes. Gaming phone, no issues.', hoursAgo: 74, imeiBody: '86453806000019', dualSim: true),
  CatalogItem(photo: 'oneplusnord', secondPhoto: true, category: 'smartphone', brand: 'OnePlus', model: 'Nord', storageGb: 128, color: 'Blue Marble',
      price: 36000, condition: 'fair', seller: 'bot_zain', title: 'OnePlus Nord 8/128 Blue Marble',
      description: 'Smooth 90Hz AMOLED. Minor scratches on the back, screen is perfect.', hoursAgo: 120, imeiBody: '86684107000012', dualSim: true),
  CatalogItem(photo: 'zflip5', secondPhoto: true, category: 'smartphone', brand: 'Samsung', model: 'Galaxy Z Flip5', storageGb: 256,
      price: 155000, condition: 'good', seller: 'bot_ayesha', title: 'Galaxy Z Flip5 8/256 foldable',
      description: 'Large Flex Window cover screen. Crease barely visible, hinge is tight.', hoursAgo: 19, imeiBody: '35290611000102'),
  CatalogItem(photo: 'zfold5', secondPhoto: true, category: 'smartphone', brand: 'Samsung', model: 'Galaxy Z Fold5', storageGb: 512,
      price: 275000, condition: 'good', seller: 'bot_shop', title: 'Galaxy Z Fold5 12/512 PTA',
      description: 'Shop-checked foldable, inner screen without dead pixels. 7-day shop warranty.', hoursAgo: 27, imeiBody: '35290611000110', dualSim: true),
  CatalogItem(photo: 'redminote12', secondPhoto: true, category: 'smartphone', brand: 'Xiaomi', model: 'Redmi Note 12', storageGb: 128, color: 'Mint Green',
      price: 34000, condition: 'good', seller: 'bot_fahad', title: 'Redmi Note 12 8/128 Mint Green',
      description: '120Hz AMOLED, 33W charging. Used with cover, box available.', hoursAgo: 100, imeiBody: '86281206000024', dualSim: true),

  // ------------------------------------------------------------ tablets (cellular models have an IMEI)
  CatalogItem(photo: 'ipadpro', category: 'tablet', brand: 'Apple', model: 'iPad Pro 11-inch (M4) Wi-Fi + Cellular', storageGb: 256, color: 'Space Black',
      price: 345000, condition: 'like_new', seller: 'bot_shop', title: 'iPad Pro M4 11" 256GB Cellular',
      description: 'OLED Tandem display, M4 chip. Box packed accessories, shop warranty.', hoursAgo: 8, imeiBody: '35391511000073'),
  CatalogItem(photo: 'ipad10', secondPhoto: true, category: 'tablet', brand: 'Apple', model: 'iPad (10th generation) Wi-Fi + Cellular', storageGb: 64, color: 'Pink',
      price: 98000, condition: 'good', seller: 'bot_fahad', title: 'iPad 10th gen 64GB Cellular, Pink',
      description: 'Works with a SIM for internet anywhere. Battery health 91%.', hoursAgo: 28, imeiBody: '35391511000081'),
  CatalogItem(photo: 'ipadmini6', secondPhoto: true, category: 'tablet', brand: 'Apple', model: 'iPad mini (6th generation) Wi-Fi + Cellular', storageGb: 64,
      price: 105000, condition: 'good', seller: 'bot_ayesha', title: 'iPad mini 6 64GB Cellular',
      description: 'Perfect size for reading and notes. Apple Pencil 2 support.', hoursAgo: 46, imeiBody: '35391511000099'),
  CatalogItem(photo: 'tabs9', secondPhoto: true, category: 'tablet', brand: 'Samsung', model: 'Galaxy Tab S9 5G', storageGb: 128, color: 'Graphite',
      price: 165000, condition: 'like_new', seller: 'bot_omar', title: 'Galaxy Tab S9 5G with S Pen',
      description: 'Dynamic AMOLED 2X, IP68. S Pen included, box available.', hoursAgo: 16, imeiBody: '35290611000078'),
  CatalogItem(photo: 'taba9', secondPhoto: true, category: 'tablet', brand: 'Samsung', model: 'Galaxy Tab A9+ 5G', storageGb: 128, color: 'Navy',
      price: 62000, condition: 'good', seller: 'bot_usman', title: 'Galaxy Tab A9+ 5G 8/128',
      description: '11-inch 90Hz screen, quad speakers. Great for online classes.', hoursAgo: 64, imeiBody: '35290611000086'),

  // ------------------------------------------------------------ smartwatches (LTE models have an IMEI)
  CatalogItem(photo: 'aws9', category: 'smartwatch', brand: 'Apple', model: 'Apple Watch Series 9 45mm GPS + Cellular', color: 'Midnight',
      price: 72000, condition: 'good', seller: 'bot_ali', title: 'Apple Watch Series 9 45mm Cellular',
      description: 'eSIM works with Jazz and Zong. Battery 96%. Extra sport band.', hoursAgo: 24, imeiBody: '35391511000107'),
  CatalogItem(photo: 'awultra', secondPhoto: true, category: 'smartwatch', brand: 'Apple', model: 'Apple Watch Ultra 49mm', color: 'Natural Titanium',
      price: 145000, condition: 'good', seller: 'bot_sara', title: 'Apple Watch Ultra 49mm Titanium',
      description: 'Sapphire glass, no scratches. Ocean band and charger included.', hoursAgo: 38, imeiBody: '35391511000115'),
  CatalogItem(photo: 'galaxywatch6', secondPhoto: true, category: 'smartwatch', brand: 'Samsung', model: 'Galaxy Watch6 Classic 43mm LTE', color: 'Black',
      price: 58000, condition: 'like_new', seller: 'bot_bilal', title: 'Galaxy Watch6 Classic LTE 43mm',
      description: 'Rotating bezel, eSIM support. Box and charger included.', hoursAgo: 54, imeiBody: '35290611000094'),
  CatalogItem(photo: 'pixelwatch2', secondPhoto: true, category: 'smartwatch', brand: 'Google', model: 'Pixel Watch 2 LTE 41mm',
      price: 62000, condition: 'good', seller: 'bot_fahad', title: 'Pixel Watch 2 LTE',
      description: 'Fitbit health tracking, eSIM. Light use, charger included.', hoursAgo: 80, imeiBody: '35850012000030'),

  // ------------------------------------------------------------ keypad phones
  CatalogItem(photo: 'nokia105', secondPhoto: true, category: 'keypad', brand: 'Nokia', model: '105', color: 'Charcoal',
      price: 2800, condition: 'good', seller: 'bot_zain', title: 'Nokia 105 dual SIM',
      description: 'Long battery, torch and FM radio. PTA approved.', hoursAgo: 15, imeiBody: '35683709000016', dualSim: true),
  CatalogItem(photo: 'nokia3310', secondPhoto: true, category: 'keypad', brand: 'Nokia', model: '3310 (2017)', color: 'Dark Blue',
      price: 4500, condition: 'like_new', seller: 'bot_shop', title: 'Nokia 3310 (2017) Dark Blue',
      description: 'Classic design with Snake game. Box packed, shop warranty.', hoursAgo: 33, imeiBody: '35683709000024', dualSim: true),
  CatalogItem(photo: 'nokia6310', category: 'keypad', brand: 'Nokia', model: '6310 (2021)', color: 'Black',
      price: 6500, condition: 'good', seller: 'bot_hina', title: 'Nokia 6310 big screen keypad',
      description: '2.8-inch screen and big buttons, ideal for parents.', hoursAgo: 72, imeiBody: '35683709000032', dualSim: true),
  CatalogItem(photo: 'nokia8210', category: 'keypad', brand: 'Nokia', model: '8210', color: 'Blue',
      price: 6500, condition: 'fair', seller: 'bot_ali', title: "Nokia 8210 original, collector's piece",
      description: 'Original 1999 Nokia 8210 in working condition. Battery holds a day.', hoursAgo: 110, imeiBody: '35683709000040'),
  CatalogItem(photo: 'nokia150', category: 'keypad', brand: 'Nokia', model: '150', color: 'Black',
      price: 4200, condition: 'good', seller: 'bot_zain', title: 'Nokia 150 with camera',
      description: 'Dual SIM, camera and memory card slot. Charger included.', hoursAgo: 96, imeiBody: '35683709000057', dualSim: true),
];
