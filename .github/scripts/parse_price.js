const fs = require('fs');
const path = require('path');
const XLSX = require('xlsx');

console.log('=== PARSER V16 ===');

const INCLUDE_TABLETS = false;
const SECTIONS = { 'ДИСПЛЕИ': 'display', 'БАТАРЕИ ОРИГИНАЛЬНЫЕ': 'battery' };
const BRANDS = [
  [/^(Huawei\s+)?Honor\b/i, 'Honor'], [/^Huawei\b/i, 'Huawei'],
  [/^(Apple\s+)?iPhone\b/i, 'Apple'], [/^Samsung\b/i, 'Samsung'],
  [/^(Xiaomi|Redmi|Poco)\b/i, 'Xiaomi'], [/^Realme\b/i, 'Realme'],
  [/^OPPO\b/i, 'OPPO'], [/^Vivo\b/i, 'Vivo'], [/^OnePlus\b/i, 'OnePlus'],
  [/^(Google\s+)?Pixel\b/i, 'Google'], [/^Google\b/i, 'Google'],
  [/^Tecno\b/i, 'Tecno'], [/^Infinix\b/i, 'Infinix'], [/^Itel\b/i, 'Itel'],
  [/^Nokia\b/i, 'Nokia'], [/^Motorola\b/i, 'Motorola'], [/^Sony\b/i, 'Sony'],
  [/^Meizu\b/i, 'Meizu'], [/^ZTE\b/i, 'ZTE'], [/^Nothing\b/i, 'Nothing'],
];
// Всё, что идёт после этих слов, — не название модели
const TAIL = /\s+(\+|с рамкой|в рамке|тачскрин|премиум|усиленн|ориг|VoltPack|Zevo|JCID|JC\b|Pisen|Hi-Copy|GENUINE|AAA?\b|OLED|AMOLED|In-?Cell|TFT|LCD|\d{3,5}\s?mAh|широкий|узкий|обратная).*$/i;
const PART_CODE = /^(BL-?[A-Z0-9]+|B[MNP][A-Z0-9]{1,4}|BLP[A-Z0-9]+|HB[A-Z0-9]{5,}|Li\d{4}\w+|EB-\w+|SCUD\S*|HQ-\S+|WT-\S+|\d{6}-\d{4,5}|A\d{4})$/;
const SAMSUNG_CODE = /\b(?:SM-)?([AGJMNSTXFEP]\d{3}[A-Z]{0,2}|i\d{4})\b/g;

// Коды батарей, которые встречаются внутри названий (Nokia, Meizu, Huawei)
const BATTERY_CODE = /\b(HB[A-Z0-9]{2,}(-[A-Z0-9]+)?\+?|HWBAS\d|B[LPV]-?[A-Z0-9]{2,3}|BV-\w+|(HE|HQ|LC|CN|WT|BA)\d{3}|P6[56]0|BT\d{2}[A-Z]?|BU\d{2}|BR\d{2})(?![\w-])/g;
// Допустимые названия Galaxy — всё прочее (EB454357VU, B500AE, SP4960C3B) отбрасывается
const GALAXY_NAME = /^(A\d{1,2}[se]?|J\d|M\d{2}|S\d{1,2}e?|S I{2,3}|Note|Z (Flip|Fold)\d?|Ace|Alpha|Core|Grand|Mega|Premier|Star|Y)(\s|$)/i;

// ---------- Чтение файла ----------
const priceDate = (f) => {
  const m = f.match(/(\d{2})\.(\d{2})\.(\d{4})/);
  return m ? `${m[3]}${m[2]}${m[1]}` : '';
};
const files = ['.', 'price']
  .filter((d) => fs.existsSync(d))
  .flatMap((d) => fs.readdirSync(d).map((f) => path.join(d, f)))
  .filter((f) => /\.xlsx?$/i.test(f) && !path.basename(f).startsWith('~$'))
  .sort((a, b) => priceDate(b).localeCompare(priceDate(a)));

function fail(msg) {
  console.error('ОШИБКА:', msg);
  process.exit(1); // сборка останавливается, чтобы не опубликовать пустой прайс
}
if (!files.length) fail('Excel-файл не найден');
console.log('FILE:', files[0]);

const wb = XLSX.readFile(files[0]);
const rows = XLSX.utils.sheet_to_json(wb.Sheets[wb.SheetNames[0]], { header: 1, defval: null });

let nameCol = -1;
let priceCol = -1;
for (const row of rows.slice(0, 25)) {
  (row || []).forEach((v, c) => {
    const s = String(v || '').toLowerCase();
    if (s.includes('номенклатура')) nameCol = c;
    if (s.includes('оптов')) priceCol = c;
  });
}
if (nameCol < 0 || priceCol < 0) fail('Не найдены колонки названия и оптовой цены');

const toNum = (v) =>
  typeof v === 'number' ? v : parseFloat(String(v || '').replace(/\s/g, '').replace(',', '.')) || 0;

// ---------- Отбор строк по разделам ----------
const source = [];
const rejected = [];
let section = null;
for (const row of rows) {
  const name = String((row || [])[nameCol] || '').replace(/\s+/g, ' ').trim();
  if (!name) continue;
  const price = toNum(row[priceCol]);
  if (price <= 0) {
    section = SECTIONS[name.toUpperCase()] || null;
    continue;
  }
  if (!section) continue;
  const prefix = section === 'display' ? /^Дисплей / : /^АКБ /;
  if (!prefix.test(name) || /\d+\s*pin\b/i.test(name)) {
    rejected.push(`не товар раздела | ${name}`);
    continue;
  }
  source.push({ category: section, name, price, body: name.replace(prefix, '').replace(/,\s*шт\.?$/i, '') });
}

// ---------- Samsung: словарь «код → модель» из самого прайса ----------
function samsungNames(body) {
  const m = body.match(/Gala[xg]y\s+([^()+]+)/i);
  if (!m) return [];
  const out = [];
  let prev = '';
  for (let seg of m[1].replace(TAIL, '').split('/')) {
    seg = seg.replace(/Gala[xg]y\s*/i, '').replace(/["'”]/g, '').replace(/\b(Wi-?Fi|LTE|DS|Duos)\b/gi, '').trim();
    if (!seg || PART_CODE.test(seg) && !/^[AMS]\d{2}$/.test(seg)) continue;
    if (/^[45]G$/i.test(seg)) {
      if (!prev) continue;
      seg = `${prev.replace(/\s[45]G$/i, '')} ${seg}`;
    }
    seg = seg.replace(/^j(?=\d)/, 'J').replace(/^(A\d+)S\b/, '$1s');
    if (!GALAXY_NAME.test(seg) || /^S6 lite/i.test(seg)) continue;
    prev = seg;
    // Год оставляем только там, где он отличает разные телефоны (A5 2016, J7 2017)
    if (!/^(A[3-9]|J\d)( Prime| Plus)?( 20\d\d)/.test(seg)) seg = seg.replace(/\s20\d\d\b/, '');
    out.push(`Galaxy ${seg.trim()}`);
  }
  return out;
}

const codeMap = new Map();
for (const s of source) {
  if (!/^Samsung\b/i.test(s.body)) continue;
  const names = samsungNames(s.body);
  const codes = [...s.body.matchAll(SAMSUNG_CODE)].map((m) => m[1]);
  // Запоминаем только однозначные пары
  if (names.length === 1) codes.forEach((c) => codeMap.set(c, names[0]));
  else if (names.length === codes.length) codes.forEach((c, i) => codeMap.set(c, names[i]));
}

// ---------- Названия моделей ----------
function modelPart(s) {
  if (s.category === 'display') return s.body.split('+')[0].replace(TAIL, '');
  // АКБ: модель либо перед скобками, либо внутри них (после кода батареи)
  const m = s.body.match(/^([^(]*)(?:\((.*?)\))?/);
  const head = m[1].replace(TAIL, '').trim();
  const words = head.split(/[\s/]+/);
  const onlyCodes = words.slice(1).every((w) => PART_CODE.test(w));
  if (onlyCodes && m[2]) return `${words[0]} ${m[2]}`;
  return head.split(' ').filter((w) => !PART_CODE.test(w)).join(' ');
}

function phoneModels(s) {
  let text = s.body.startsWith('Samsung ') ? '' : modelPart(s);

  if (/^Samsung\b/i.test(s.body)) {
    let names = samsungNames(s.body);
    if (!names.length) {
      names = [...s.body.matchAll(SAMSUNG_CODE)].map((m) => codeMap.get(m[1])).filter(Boolean);
    }
    return names.map((model) => ({ brand: 'Samsung', model }));
  }

  text = text
    .replace(/\bHnor\b/gi, 'Honor')
    .replace(/\bRedmi\b/gi, 'Redmi')
    // скобки с кодами убираем, но оставляем Nothing Phone (2a)
    .replace(/\((?!\d[a-z]?\))[^()]*\)?/g, ' ')
    .replace(/\b(Wi-?Fi|LTE)\b/gi, ' ')
    .replace(/\b\d{1,2}\.\d{1,2}["'”]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();

  const first = BRANDS.find(([re]) => re.test(text));
  if (!first) return [];

  const out = [];
  let brand = first[1];
  let prev = '';
  for (let seg of text.split(/[\/\\]/)) {
    seg = seg.replace(BATTERY_CODE, ' ').replace(/тех\.?\s*упак/gi, ' ').replace(/\s+/g, ' ').trim();
    if (!seg || PART_CODE.test(seg) && !/^A\d{1,3}$/.test(seg)) continue;

    const found = BRANDS.find(([re]) => re.test(seg));
    if (found) {
      if (found[1] !== brand) prev = '';
      brand = found[1];
    } else if (/^(Nova|Mate|P Smart|Enjoy)\b/i.test(seg)) {
      brand = 'Huawei';
    } else if (/^Narzo\b/i.test(seg)) {
      brand = 'Realme';
    }

    // Убираем марку, кроме тех случаев, где она часть названия
    seg = seg
      .replace(/^Huawei\s+(?=Honor\b)/i, '')
      .replace(/^(Huawei|Realme|OPPO|Vivo|OnePlus|Tecno|Infinix|Itel|Nokia|Motorola|Sony|Meizu|ZTE|Nothing|Apple)\s+/i, '')
      .replace(/^Google\s+/i, '')
      .trim();
    // «OPPO Realme C75», «HE317 Nokia 6» — после снятия префикса марка могла смениться
    const inner = BRANDS.find(([re]) => re.test(seg));
    if (inner && inner[1] !== brand) brand = inner[1];
    seg = seg.replace(/^(Realme|Nokia)\s+/i, '');
    if (brand === 'Sony') seg = seg.replace(/\b([CDEFGHI]\d{4}|M35h)\b/g, '').trim();
    if (!seg) continue;
    if (brand === 'Xiaomi') seg = seg.replace(/^Xiaomi\s+(?=(Redmi|Poco|Mi)\b)/i, '');

    // «Pad 7/7 Pro»: сокращение после планшета — тоже планшет
    if (!INCLUDE_TABLETS && isTablet(prev) && /^(\d|Pro|Plus)/i.test(seg)) continue;

    // Сокращённая запись: «5G», «Pro», «40 Pro», «Note 10S»
    if (/^[45]G$/i.test(seg)) {
      if (!prev) continue;
      seg = `${prev.replace(/\s[45]G$/i, '')} ${seg}`;
    } else if (/^(Pro|Plus|Max|Lite|Ultra)\b/i.test(seg)) {
      if (!prev) continue;
      seg = `${prev.replace(/(\s(Pro|Plus|Max|Lite|Ultra|[45]G))+$/i, '')} ${seg}`;
    } else if (brand === 'Xiaomi' && (/^(Note|K\d)/i.test(seg) || (/^Redmi\b/i.test(prev) && /^(A\d|\d)/i.test(seg)) || /^A3 Pro/i.test(seg))) {
      seg = `Redmi ${seg}`;
    } else if (/^Poco\b/i.test(prev) && /^([CFMX]\d)/i.test(seg)) {
      seg = `Poco ${seg}`;
    } else if (/^(\d|Go\b)/i.test(seg) && brand !== 'Xiaomi' && brand !== 'Realme') {
      const family = prev.match(/^(Pova|Spark|Camon|Hot|Note|Smart|Pixel|Nord|Nova)\b/i);
      if (family) seg = `${family[1]} ${seg}`;
    }
    if (/^Nova\b/i.test(prev) && /^Y\d/i.test(seg)) seg = `Nova ${seg}`;
    prev = seg;

    // Внутри «Huawei Honor …» бывают модели Huawei и сокращения Honor
    if (brand === 'Honor' && /^(P\d|Y\d|Mate|Nova|P Smart|Ascend)/i.test(seg)) brand = 'Huawei';
    if (brand === 'Huawei' && /^X\d/i.test(seg)) brand = 'Honor';
    if (brand === 'Huawei' && /^([MT]\d|Wiko)/i.test(seg)) continue;
    if (brand === 'Honor' && /^X\d/i.test(seg)) seg = `Honor ${seg}`;
    // Голое число («8», «13R», «3.4») дополняем маркой
    if (/^\d/.test(seg) && brand !== 'Apple') seg = `${brand} ${seg}`;

    // iPhone: «iPhone XS/XS Max»
    let model = brand === 'Apple' && !/^iPhone/i.test(seg) ? `iPhone ${seg}` : seg;
    model = model.replace(/["'”]/g, '').replace(/\s+/g, ' ').trim();
    model = model.replace(/^(\S+)\s+\1\b/i, '$1');
    if (/^Xiaomi (\d{4}[A-Z0-9]{3,}|BR50)$/i.test(model)) continue;
    if (!/\d|iPhone X|Nord/i.test(model) && model.split(' ').length < 2) continue;
    out.push({ brand, model });
  }
  return out;
}

const isAccessory = (m) => /\b(Watch|AirPods|Band|Buds|Charge)\b/i.test(m);
const isTablet = (m) => /(\bTab\b|Pad\b|Megapad)/i.test(m);

// ---------- Вариант запчасти ----------
function variant(s) {
  const original =
    (/ориг|original|сервис|донор/i.test(s.name) || /(^|\s)(100%\s*)?OR(\s|,|$)/.test(s.name)) &&
    !/неориг/i.test(s.name);
  const frame = s.category === 'display' && /в рамке|с рамкой/i.test(s.name) ? ', в рамке' : '';

  if (original) return { label: `Оригинал / Сервисный${frame}`, is_budget: false, rank: 0 };
  if (s.category === 'battery') {
    const maker = s.name.match(/VoltPack|Zevo|JCID|Pisen|премиум|усиленная/i);
    return { label: maker ? `Аналог (${maker[0]})` : 'Аналог (стандарт)', is_budget: true, rank: 5 };
  }
  const types = [
    [/oled/i, 'OLED/AMOLED', 1], [/in-?cell/i, 'INCELL', 2], [/\btft\b/i, 'TFT', 3], [/\blcd\b/i, 'LCD', 4],
  ];
  const t = types.find(([re]) => re.test(s.name)) || [null, 'стандарт', 5];
  return { label: `Аналог (${t[1]})${frame}`, is_budget: true, rank: t[2] };
}

// ---------- Группировка ----------
const groups = new Map();
const accepted = [];
for (const s of source) {
  const models = phoneModels(s).filter(
    (p) => !isAccessory(p.model) && (INCLUDE_TABLETS || !isTablet(p.model)),
  );
  if (!models.length) {
    rejected.push(`нет модели телефона | ${s.name}`);
    continue;
  }
  const v = variant(s);
  accepted.push(`${s.name}  ->  ${models.map((p) => p.model).join(' ; ')}`);
  for (const { brand, model } of models) {
    const key = `${s.category}|${brand}|${model.toLowerCase()}`;
    if (!groups.has(key)) groups.set(key, { category: s.category, brand, model, variants: [] });
    groups.get(key).variants.push({ ...v, price: s.price });
  }
}

const byRank = (a, b) => a.rank - b.rank || a.price - b.price;
const items = [];
for (const g of groups.values()) {
  if (g.category === 'display') {
    const analogs = g.variants.filter((v) => v.is_budget).map((v) => v.price);
    const minAnalog = analogs.length ? Math.min(...analogs) : 0;
    g.variants = g.variants.map((v) =>
      !v.is_budget && (v.price < 1800 || v.price < minAnalog)
        ? { ...v, label: 'Аналог (стандарт)', is_budget: true, rank: 5 }
        : v,
    );
  }
  // Один вариант на каждое название (цвета объединяются), с минимальной ценой
  const unique = new Map();
  for (const v of g.variants.sort(byRank)) if (!unique.has(v.label)) unique.set(v.label, v);
  const variants = [...unique.values()].map(({ label, price, is_budget }) => ({ label, price, is_budget }));
  items.push({ category: g.category, brand: g.brand, model: g.model, price: variants[0].price, variants });
}
if (!items.length) fail('Не найдено ни одной модели');

// ---------- Диагностика ----------
const brandCounts = {};
items.forEach((i) => {
  const k = `${i.category}/${i.brand}`;
  brandCounts[k] = (brandCounts[k] || 0) + 1;
});
const sample = (a, n) => a.filter((_, i) => i % Math.max(1, Math.floor(a.length / n)) === 0).slice(0, n);
console.log('ПРОЧИТАНО СТРОК:', rows.length);
console.log('В РАЗДЕЛАХ ДИСПЛЕИ/АКБ:', source.length);
console.log('ПРИНЯТО СТРОК:', accepted.length, '| ОТСЕЯНО:', rejected.length);
console.log('МОДЕЛЕЙ:', items.length);
console.log('ПО БРЕНДАМ:', brandCounts);
console.log('ПРИМЕРЫ ПРИНЯТЫХ:\n' + sample(accepted, 25).join('\n'));
console.log('ПРИМЕРЫ ОТСЕЯННЫХ:\n' + sample(rejected, 40).join('\n'));

fs.mkdirSync('assets', { recursive: true });
fs.writeFileSync(
  'assets/prices.json',
  JSON.stringify({ version: process.env.PRICE_VERSION || String(Date.now()), items }, null, 2),
);
console.log('SAVED TO assets/prices.json');
