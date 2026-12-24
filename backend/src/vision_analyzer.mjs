import { RESPONSE_SCHEMA, SYSTEM_PROMPT } from './photo_prompt.mjs';
import { mergeItems, photoItem } from './photo_items.mjs';

const DISCLAIMER =
  'The foods and amounts are estimated from the photo, and oil, ghee and sugar cannot be seen. Check each food before you save it.';
const UNREADABLE = 'The photo could not be read. Please try again or enter the foods by hand.';

const failure = (message, code, statusCode, cause) =>
  Object.assign(new Error(message), { code, statusCode, cause });

const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

/** Reads the JSON object in the answer, also when there is text around it. */
function parseAnswer(text) {
  for (const candidate of [text, text.slice(text.indexOf('{'), text.lastIndexOf('}') + 1)]) {
    try {
      const value = JSON.parse(candidate);
      if (value && typeof value === 'object') return value;
    } catch {
      // Try the next one.
    }
  }
  return { items: [], notes: [UNREADABLE] };
}

/** Asks Gemini what is on the photo. The key stays on the server. */
export async function analyzeFoodPhotoWithGemini({
  imageBase64,
  mimeType,
  contextNote = '',
  requestId = '',
  apiKey = process.env.GEMINI_API_KEY,
  model = process.env.GEMINI_MODEL || 'gemini-2.5-flash',
  fetchImpl = fetch,
}) {
  if (!apiKey || apiKey === 'your_gemini_api_key_here') {
    throw failure('Photo recognition is not set up on this server (GEMINI_API_KEY is missing).', 'MISSING_API_KEY', 503);
  }

  const question = contextNote
    ? `What is on this photo? The person adds: "${contextNote.replace(/"/g, "'")}". Use this for amounts and hidden ingredients, but still list everything that you see.`
    : 'What is on this photo?';
  const request = (full) => ({
    systemInstruction: { parts: [{ text: SYSTEM_PROMPT }] },
    contents: [{ role: 'user', parts: [{ inlineData: { mimeType, data: imageBase64 } }, { text: question }] }],
    generationConfig: {
      temperature: 0.1,
      responseMimeType: 'application/json',
      ...(full
        ? {
            responseSchema: RESPONSE_SCHEMA,
            mediaResolution: 'MEDIA_RESOLUTION_HIGH',
            thinkingConfig: { thinkingBudget: 2048 },
          }
        : {}),
    },
  });

  const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;
  let full = /gemini-(2\.5|[3-9])/i.test(model);
  let response = null;
  let problem = '';
  for (let attempt = 0; attempt < 3; attempt++) {
    try {
      response = await fetchImpl(endpoint, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'x-goog-api-key': apiKey },
        body: JSON.stringify(request(full)),
        signal: AbortSignal.timeout(55000),
      });
    } catch (cause) {
      if (attempt === 2) {
        throw failure('The photo service could not be reached. Please try again.', 'UPSTREAM_NETWORK_ERROR', 502, cause);
      }
      await wait(1000 * (attempt + 1));
      continue;
    }
    if (response.ok) break;
    problem = await response.text().catch(() => '');
    if (response.status === 400 && full && /thinking|mediaResolution|responseSchema|propertyOrdering/i.test(problem)) {
      full = false; // An older model without these settings.
      continue;
    }
    if (response.status !== 429 && response.status < 500) break;
    if (attempt < 2) await wait(1000 * (attempt + 1));
  }

  if (!response?.ok) {
    const status = response?.status ?? 502;
    console.warn(`[nutrition] photo service answered ${status}: ${problem.slice(0, 200)}`);
    throw failure(
      status === 429
        ? 'Too many photos were read in a short time. Please try again in a minute.'
        : 'The photo service has a problem right now. Please try again later.',
      'UPSTREAM_VISION_ERROR',
      status === 429 || status >= 500 ? 502 : 400,
    );
  }

  const body = await response.json();
  const answer = parseAnswer(
    (body?.candidates?.[0]?.content?.parts ?? []).map((part) => part?.text || '').join('').trim(),
  );
  const found = Array.isArray(answer.items) ? answer.items.filter((item) => item && typeof item === 'object') : [];
  const { items, totals } = mergeItems(found.map(photoItem));
  const notes = answer.notes ?? answer.uncertaintyNotes;
  return {
    requestId,
    provider: `gemini:${model}`,
    analyzedAtMs: Date.now(),
    estimateDisclaimer: DISCLAIMER,
    uncertaintyNotes: Array.isArray(notes) ? notes.map((note) => String(note).trim()).filter(Boolean).slice(0, 4) : [],
    totals,
    items,
  };
}
