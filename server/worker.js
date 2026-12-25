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

const VARIETIES = [
  'SAMMAZ 15', 'SAMMAZ 17', 'SAMMAZ 29', 'SAMMAZ 34', 'SAMMAZ 50', 'OBA SUPER 2', 'EVDT 99',
  'POOL 16 DT', 'TZEE-W', 'ABA WHITE', 'ACROSS 97', 'SUWAN 1', 'EARLY THRIVING',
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
