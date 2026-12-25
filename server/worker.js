// MaizeGuard server: holds the Groq and YarnGPT keys so the app never does (ADR-003).
//   POST /advice {classId, variety?, language}  -> {text, model}
//   POST /speech {text, language}               -> audio/mpeg

const DISEASES = [
  {
    name: 'Northern Corn Leaf Blight',
    shortName: 'NCLB',
    actives: [
      'mancozeb (protectant, contact)',
      'azoxystrobin (strobilurin)',
      'propiconazole (triazole)',
    ],
  },
  {
    name: 'Common Rust',
    shortName: 'Rust',
    actives: ['propiconazole or tebuconazole (triazole)', 'azoxystrobin (strobilurin)'],
  },
  {
    name: 'Gray Leaf Spot',
    shortName: 'GLS',
    actives: [
      'azoxystrobin or pyraclostrobin (strobilurin)',
      'propiconazole (triazole), often tank-mixed with a strobilurin',
    ],
  },
  { name: 'Healthy', shortName: 'Healthy', actives: [] },
];

// Copied from mobile/lib/constants/varieties.dart; the test compares them.
const VARIETIES = [
  'SAMMAZ 15', 'SAMMAZ 17', 'SAMMAZ 29', 'SAMMAZ 34', 'SAMMAZ 50', 'OBA SUPER 2', 'EVDT 99',
  'POOL 16 DT', 'TZEE-W', 'ABA WHITE', 'ACROSS 97', 'SUWAN 1', 'EARLY THRIVING', 'NARZO-17',
  'NARZO-18', 'NARZO-15', 'NARZO-16', 'NARZO-20', 'NARZO-21', 'NARZO-24', 'NARZO-25', 'NARZH-1',
  'NARZH-2', 'NARZH-3', 'NARZH-4', 'NARZH-6', 'NARZH-7', 'NARZH-8', 'NARZH-9', 'NARZH-10',
  'NARZH-11', 'NARZH-12', 'NARZH-13', 'NARZH-14', 'NARZH-5', 'NARZO-1', 'NARZO-2', 'NARZO-3',
  'NARZO-4', 'NARZO-5', 'NARZO-6', 'NARZO-7', 'SAMMAZ-7', 'NARZO-9', 'NARZO-10', 'NARZO-11',
  'NARZO-12', 'SAMMAZ-8', 'SAMMAZ-9', 'NARZO-19', 'NARZO-22', 'NARZO-23', 'NARZO-26', 'NARZO-27',
  'NARZO-28', 'NARZO-29', 'NARZO-30', 'NARZH-15', 'NARZH-16', 'NARZH-17', 'NARZH-18', 'NARZH-20',
  'SUWAN 1-SR', 'TZL COMPOSITE 4-SR', 'EV-9043 DMRR-SR', 'OLOYIN', 'SAMMAZ-11', 'SAMMAZ-12',
  'SAMMAZ 13', 'OBA-FEMI', 'OBA-99', 'OBA-98', 'YELLOW POPCORN COMPOSITE', 'WHITE POPCORN',
  'SAMMAZ 14', 'SAMMAZ 16', 'FARALOKUN', 'MAYOWA', 'BR9943 DMRSR', 'BR9928 DMRSR', 'AMA TZBR-W',
  'TZBR ELD 3-W', 'SAMMAZ 18', 'SAMMAZ 19', 'SAMMAZ 20', 'SAMMAZ 21', 'SAMMAZ 26', 'SAMMAZ 27',
  'SAMMAZ 28', 'SAMMAZ 30', 'SAMMAZ 31', 'SAMMAZ 22', 'SAMMAZ 23', 'SAMMAZ 24', 'SAMMAZ 25',
  'OBA SUPER 3', 'OBA SUPER 4', 'OBA SUPER 5', 'OBA SUPER 6', 'OBA SUPER 7', 'OBA SUPER 9',
  'SAMMAZ 32', 'SAMMAZ 33', 'SAMMAZ 35', 'SAMMAZ 36', 'SAMMAZ 37', 'IFE MAIZEHYB-1',
  'IFE MAIZEHYB-2', 'IFE MAIZEHYB-3', 'IFE MAIZEHYB-4', 'SNK2778', 'SAMMAZ 38', 'SAMMAZ 39',
  'IFE MAIZEHYB-5', 'IFE MAIZEHYB-6', 'SAMMAZ 40', 'SC719', '30Y87', '30F32', 'P48W01', 'P48W03',
  'SAMMAZ 41', 'SAMMAZ 42', 'SAMMAZ 43', 'SAMMAZ 44', 'SAMMAZ 45', 'IFE MAIZE HYB-7',
  'IFE MAIZE HYB-8', 'SC651', 'DK234', 'DK777', 'DK818', 'DK920', 'OBA SUPER 11', 'OBA SUPER 13',
  'SAMMAZ 46', 'SAMMAZ 47', 'SAMMAZ 48', 'SAMMAZ 49', 'SAMMAZ 51', 'SAMMAZ 52', 'SAMMAZ 53',
  'SAMMAZ 54', 'SC612', 'SC649', 'DK390', 'DK7508', 'P3966W', 'P4063W', 'P4226', 'WE3205', 'DKB350',
  'AMANA-1', 'AMANA-2', 'SAMMAZ 55', 'SAMMAZ 56', 'SAMMAZ 57', 'SAMMAZ 58', 'ZUMA 450', 'ZUMA 500',
  'SC667', 'SC419', 'ILOMAZ 1', 'SAMMAZ 59', 'SAMMAZ 60', 'SAMMAZ 61', 'SAMMAZ 62', 'SAMMAZ 63',
  'HAKIMI 1', 'HAKIMI 2', 'HAKIMI 3', 'DK7500', 'SAMMAZ 64', 'SAMMAZ 65', 'SAMMAZ 66', 'SAMMAZ 67',
  'SAMMAZ 68', 'OBA SUPER 15', 'OBA SUPER 17', 'SC737', 'VSL 2101', 'VSL 2102', 'VSL 2065',
  'ILOMAZ 2', 'WAC58PVEE', 'WAC 42PVEE', 'WACQ6', 'WAC55E', 'WAC14M5', 'SAMLAK 2609MW',
  'SAMLAK 1608LY', 'OBA SUPER 8', 'VSL 2201', 'PAC740', 'SAMMAZ 69', 'SC 423', 'SC 555',
  'ARTMAZ 01', 'ARTMAZ 02', 'SAMMAZ 70', 'SAMMAZ 71', 'CHAMPION GOLD 68', 'SC 417', 'SC 665',
  'KABAMANOJ', 'GOLDEN MH1-W', 'GOLDEN MH2-Y', 'SAMMAZ 72T', 'SAMMAZ 73T', 'SAMMAZ 74T',
  'SAMMAZ 75T', 'ILOMAZ 3', 'SAMMAZ 76', 'ETG M401', 'ETG M601', 'SAMMAZ 77', 'SC 451', 'SC 563',
  'SC 618', 'BIOSEED BS629', 'BIOSEED FIYAH 435', 'BIOSEED FIYAH 683', 'SAMMAZ 78', 'DKC90-53',
  'DKC81-81', 'ZTC9003', 'SAMLAK FAE-1', 'OBA SUPER 10', 'OBA SUPER 12', 'OBA SUPER 19',
  'ARTPOP 01', 'ARTPOP 02', 'PRH-02-Y',
];

// Each language and the YarnGPT voice that reads it.
const VOICES = { English: 'jude', Yoruba: 'idera', Igbo: 'chinenye', Hausa: 'zainab' };

// Tried in order. The test checks each id against the recorded Groq model list.
const GROQ_MODELS = ['openai/gpt-oss-120b', 'openai/gpt-oss-20b', 'llama-3.3-70b-versatile'];

const today = () => new Date().toISOString().slice(0, 10);

const YARNGPT = 'https://api.yarngpt.ai/api/v1';

const MAX_BODY = 8000;
const MAX_SPEECH = 2000; // characters
const CACHE_TTL = 60 * 60 * 24 * 90; // 90 days
const DEFAULT_DAILY_LIMIT = 300; // paid calls a day, all phones together

const FORMAT_RULES = `FORMATTING RULES:
- No markdown: no #, no ** or *, no tables or pipes.
- Plain capital letters for headings, and • for list items.
- Write so it can be read aloud without sounding like syntax.
- Keep it under 180 words.`;

export function buildPrompt(classId, variety, language) {
  const disease = DISEASES[classId];
  const varietyLine = variety ? `Crop variety: ${variety}.\n` : '';
  const languageRule =
    language === 'English'
      ? ''
      : `\nWrite the whole answer in ${language}, but keep the active ingredient names in English so they can be matched on a product label.`;

  if (disease.actives.length === 0) {
    return `Diagnosis: no disease detected.
${varietyLine}
The leaf is healthy. Do not recommend any pesticide: say plainly that no fungicide is needed now.

Structure the advisory as:
1. WHAT THIS MEANS: (2 sentences)
2. KEEP IT THAT WAY: (two field practices, e.g. scouting, spacing, residue removal)
3. WHEN TO LOOK AGAIN: (a clear timeline, and the weather that raises risk)

${FORMAT_RULES}${languageRule}`;
  }
  return `Diagnosis: ${disease.name}.
${varietyLine}
Use only these active ingredients, which control ${disease.shortName}:
${disease.actives.map((a) => `• ${a}`).join('\n')}

Rules about chemicals:
- Name active ingredients, not brand names; brands differ by market.
- Recommend nothing outside the list above. Metalaxyl and copper products, sold widely for other crops, do not control this fungus.
- Do not state any dose, rate or mixing ratio. Say the rate, the pre-harvest interval and the protective equipment are on the product label, and that an extension officer can confirm the choice locally.

Structure the advisory as:
1. WHAT IT IS: (2 sentences in plain language)
2. WHAT TO DO NOW: (three steps: the active ingredient to look for, when to spray relative to the day's heat, and what to do with badly infected leaves)
3. PREVENTION: (two practices such as resistant varieties, rotation, residue destruction)
4. RE-INSPECTION: (when to check the field again)

${FORMAT_RULES}${languageRule}`;
}

class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

const json = (body, status = 200) => Response.json(body, { status });

async function hash(text) {
  const bytes = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text));
  return [...new Uint8Array(bytes)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

/** Counts one paid call, or refuses it once the day's limit is used up. */
async function spend(env) {
  const key = `calls:${today()}`;
  const used = Number((await env.CACHE.get(key)) ?? 0);
  if (used >= Number(env.DAILY_LIMIT ?? DEFAULT_DAILY_LIMIT)) {
    throw new HttpError(503, 'daily limit reached');
  }
  // shortcut: KV can miss calls made at the same moment, so the limit is approximate;
  // use a Durable Object if it ever has to be exact.
  await env.CACHE.put(key, String(used + 1), { expirationTtl: 60 * 60 * 48 });
}

async function advice(body, env) {
  const { classId, language } = body;
  if (!Number.isInteger(classId) || !DISEASES[classId]) throw new HttpError(400, 'unknown classId');
  if (!Object.hasOwn(VOICES, language)) throw new HttpError(400, 'unknown language');
  // An unknown variety (a misread label) is left out rather than refused.
  const variety = VARIETIES.includes(body.variety) ? body.variety : null;

  const prompt = buildPrompt(classId, variety, language);
  const key = `advice:${await hash(prompt)}`;
  const cached = await env.CACHE.get(key, 'json');
  if (cached) return json(cached);

  await spend(env);
  const signal = AbortSignal.timeout(18000); // the app gives up after 20 s
  for (const model of GROQ_MODELS) {
    let text;
    try {
      const response = await fetch('https://api.groq.com/openai/v1/chat/completions', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${env.GROQ_API_KEY}` },
        body: JSON.stringify({
          model,
          messages: [
            {
              role: 'system',
              content:
                'You are an expert agronomist advising Nigerian smallholder maize farmers. Provide practical, field-tested guidance. Do not use markdown headers (#) or bold asterisks (**). Use clean plain text with simple bullet points (•).',
            },
            { role: 'user', content: prompt },
          ],
          temperature: 0.2,
          max_tokens: 800,
        }),
        signal,
      });
      if (response.status === 401 || response.status === 403) {
        console.error('Groq refused the key');
        break;
      }
      if (!response.ok) {
        console.error(`Groq ${model}: ${response.status}`);
        continue;
      }
      // Only `content` is advice; `reasoning` is the model thinking aloud (T26).
      text = (await response.json()).choices?.[0]?.message?.content?.trim();
    } catch (error) {
      console.error(`Groq ${model}: ${error}`);
      if (signal.aborted) break;
      continue;
    }
    if (!text) continue;
    const answer = { text, model };
    await env.CACHE.put(key, JSON.stringify(answer), { expirationTtl: CACHE_TTL });
    return json(answer);
  }
  throw new HttpError(502, 'advice is not available');
}

async function speech(body, env) {
  const text = typeof body.text === 'string' ? body.text.trim() : '';
  if (!text || text.length > MAX_SPEECH) throw new HttpError(400, 'text is empty or too long');
  if (!Object.hasOwn(VOICES, body.language)) throw new HttpError(400, 'unknown language');
  const voice = VOICES[body.language];

  const headers = { 'Content-Type': 'audio/mpeg' };
  const key = `speech:${await hash(`${voice}:${text}`)}`;
  const cached = await env.CACHE.get(key, 'arrayBuffer');
  if (cached) return new Response(cached, { headers });

  await spend(env);
  const audio = await synthesise(text, voice, key, env);
  await env.CACHE.put(key, audio, { expirationTtl: CACHE_TTL });
  return new Response(audio, { headers });
}

// YarnGPT works as a job: start it, ask until it is done, then fetch the file.
async function synthesise(text, voice, key, env) {
  const signal = AbortSignal.timeout(28000); // the app gives up after 30 s
  const auth = { Authorization: `Bearer ${env.YARNGPT_API_KEY}` };
  const call = async (url, options = {}) => {
    const response = await fetch(url, { ...options, signal });
    if (!response.ok) throw new Error(`HTTP ${response.status}`);
    return response;
  };
  try {
    let job = await (
      await call(`${YARNGPT}/tts`, {
        method: 'POST',
        // Same text, same day, same job: a retry after a timeout is not charged twice. At most 64 characters.
        headers: { ...auth, 'Content-Type': 'application/json', 'Idempotency-Key': await hash(`${key}:${today()}`) },
        body: JSON.stringify({ text, voice, output_format: 'mp3' }),
      })
    ).json();
    const id = job.job_id;
    while (!job.audio_url) {
      if (job.status !== 'queued' && job.status !== 'processing') throw new Error(`job ${job.status}`);
      await new Promise((resolve) => setTimeout(resolve, 1000));
      signal.throwIfAborted();
      job = await (await call(`${YARNGPT}/status/${id}`, { headers: auth })).json();
    }
    return await (await call(job.audio_url)).arrayBuffer(); // signed link, so no key is sent
  } catch (error) {
    console.error(`YarnGPT: ${error}`);
    throw new HttpError(502, 'voice is not available');
  }
}

const ROUTES = { '/advice': advice, '/speech': speech };

export default {
  async fetch(request, env) {
    try {
      const path = new URL(request.url).pathname;
      if (!Object.hasOwn(ROUTES, path)) throw new HttpError(404, 'not found');
      if (request.method !== 'POST') throw new HttpError(405, 'use POST');

      const phone = request.headers.get('CF-Connecting-IP') ?? 'unknown';
      if (!(await env.LIMITER.limit({ key: phone })).success) throw new HttpError(429, 'slow down');

      const raw = await request.text();
      if (raw.length > MAX_BODY) throw new HttpError(413, 'too long');
      let body;
      try {
        body = JSON.parse(raw);
      } catch {
        throw new HttpError(400, 'not JSON');
      }
      if (body === null || typeof body !== 'object') throw new HttpError(400, 'not an object');
      return await ROUTES[path](body, env);
    } catch (error) {
      if (error instanceof HttpError) return json({ error: error.message }, error.status);
      console.error(error);
      return json({ error: 'not available' }, 502);
    }
  },
};
