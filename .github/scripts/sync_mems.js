const fs = require('fs');

const API_KEY = process.env.MEMS_API_KEY;
const BASE_URL = 'https://b2b-mems.ru/api/v1/client-api';
const OUT_FILE = 'assets/mems_prices.json';

console.log('=== MEMS SYNC V2 ===');

function writeEmpty(reason) {
  fs.mkdirSync('assets', { recursive: true });
  fs.writeFileSync(
    OUT_FILE,
    JSON.stringify({ version: String(Date.now()), synced_at: new Date().toISOString(), items: [] }, null, 2),
  );
  console.log('MEMS: empty file written (' + reason + ')');
}

if (!API_KEY) {
  console.log('MEMS_API_KEY не задан — пропускаем');
  writeEmpty('no api key');
  process.exit(0);
}

async function fetchPage(cursor) {
  const params = new URLSearchParams({ limit: '200' });
  if (cursor) params.set('cursor', cursor);
  const url = `${BASE_URL}/changes?${params}`;

  const res = await fetch(url, {
    headers: { 'Authorization': `Bearer ${API_KEY}` },
  });

  if (res.status === 429) {
    const retry = parseInt(res.headers.get('retry-after') || '60', 10);
    console.log(`MEMS 429: ждём ${retry} сек...`);
    await new Promise((r) => setTimeout(r, retry * 1000));
    return fetchPage(cursor);
  }

  if (!res.ok) {
    const text = await res.text();
    throw new Error(`HTTP ${res.status}: ${text.slice(0, 300)}`);
  }

  return res.json();
}

const NOT_PART = [
  'шлейф', 'стекл', 'тачскрин', 'рамк', 'рамка', 'камер', 'разъем', 'разъём',
  'кнопк', 'динамик', 'микрофон', 'вибро', 'антенн', 'клемм', 'паяльн',
  'инструмент', 'станция', 'анализатор', 'плат', 'контроллер', 'bms',
  'программатор', 'jcid', 'поляриз', '2uul', 'проклейк', 'переклейк',
  'полировк', 'реставрац', 'чистк', 'наклейк', 'sim', 'лоток', 'контейнер',
  'повербанк', 'павербанк', 'power bank', 'зарядн', 'кабель', 'шнур',
  'чехол', 'держател', 'наушник', 'гарнитур', 'bluetooth'
];

const BAD_BATTERY = ['aa', 'aaa', '18650', '21700', 'крон', 'крона', 'пальчиков', 'мизинчиков', 'робот', 'пылесос'];

function detectCategory(name) {
  const low = name.toLowerCase();
  if (NOT_PART.some((w) => low.includes(w))) return null;

  if (low.includes('акб') || low.includes('аккумулятор') || low.includes('аккумуляторная батарея')) {
    if (BAD_BATTERY.some((w) => low.includes(w))) return null;
    return 'battery';
  }

  if (low.includes('дисплей') || low.includes('экран')) return 'display';
  if (low.includes('модуль') && (low.includes('amoled') || low.includes('oled') || low.includes('lcd'))) {
    return 'display';
  }
  return null;
}

function detectBrand(name) {
  if (/honor/i.test(name)) return 'Honor';
  if (/huawei/i.test(name)) return 'Huawei';
  if (/iphone|apple/i.test(name)) return 'Apple';
  if (/samsung|galaxy/i.test(name)) return 'Samsung';
  if (/xiaomi|redmi|poco/i.test(name)) return 'Xiaomi';
  if (/realme/i.test(name)) return 'Realme';
  if (/oppo/i.test(name)) return 'OPPO';
  if (/vivo/i.test(name)) return 'Vivo';
  if (/tecno/i.test(name)) return 'Tecno';
  if (/infinix/i.test(name)) return 'Infinix';
  if (/itel/i.test(name)) return 'Itel';
  if (/nokia/i.test(name)) return 'Nokia';
  if (/motorola/i.test(name)) return 'Motorola';
  if (/sony/i.test(name)) return 'Sony';
  if (/meizu/i.test(name)) return 'Meizu';
  if (/zte/i.test(name)) return 'ZTE';
  if (/oneplus/i.test(name)) return 'OnePlus';
  if (/google|pixel/i.test(name)) return 'Google';
  if (/nothing/i.test(name)) return 'Nothing';
  return 'Другие';
}

function isOriginal(name) {
  const low = name.toLowerCase();
  if (/неориг|копия|копи\b|аналог|реплик|incell|in-cell|\btft\b|эконом/i.test(low)) return false;
  return /ориг|original|100%\s*(orig|or|ориг)|\bservice\b|сервис/i.test(low);
}

function parsePrice(priceObj) {
  if (!priceObj || priceObj.amount == null) return null;
  const v = parseFloat(String(priceObj.amount).replace(',', '.'));
  return isNaN(v) ? null : v;
}

async function main() {
  let cursor = null;
  let allItems = [];
  let deletedSet = new Set();

  try {
    while (true) {
      const data = await fetchPage(cursor);
      if (data.items) allItems.push(...data.items);
      if (data.deleted_ids) data.deleted_ids.forEach((id) => deletedSet.add(id));
      if (!data.has_more) break;
      cursor = data.next_cursor;
      await new Promise((r) => setTimeout(r, 1000));
    }
  } catch (err) {
    console.error('MEMS sync error:', err.message);
    writeEmpty('api error: ' + err.message.slice(0, 80));
    process.exit(0);
  }

  allItems = allItems.filter((it) => !deletedSet.has(it.id));
  console.log(`Всего товаров MEMS: ${allItems.length}`);

  const originals = [];
  for (const it of allItems) {
    const name = it.name || '';
    if (!isOriginal(name)) continue;

    const category = detectCategory(name);
    if (!category) continue;

    const price = parsePrice(it.price);
    if (price == null || price <= 0) continue;

    const brand = detectBrand(name);

    let warehouse = '';
    let available = '';
    if (it.stocks && it.stocks.length > 0) {
      const stock = it.stocks.find((s) => s.status === 'in_stock') || it.stocks[0];
      warehouse = stock.warehouse_name || '';
      available = stock.label || String(stock.available || 0);
    }

    originals.push({
      category,
      brand,
      name,
      sku: it.sku || '',
      price,
      warehouse,
      available,
    });
  }

  console.log(`Оригиналов (дисплеи+АКБ): ${originals.length}`);

  fs.mkdirSync('assets', { recursive: true });
  fs.writeFileSync(
    OUT_FILE,
    JSON.stringify({
      version: String(Date.now()),
      synced_at: new Date().toISOString(),
      items: originals,
    }, null, 2),
  );
  console.log('SAVED TO ' + OUT_FILE);
}

main().catch((err) => {
  console.error('MEMS fatal:', err.message);
  writeEmpty('fatal: ' + err.message.slice(0, 80));
  process.exit(0);
});
