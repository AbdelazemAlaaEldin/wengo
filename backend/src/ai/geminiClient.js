/**
 * The Gemini client: one POST to generateContent, nothing more.
 * The request body is built in agent.js, so this file only owns transport,
 * timeouts, error mapping, and the dry-mode replay.
 */

import { dryModelResponse } from './dryModel.js';

export class GeminiError extends Error {
  constructor(message, { httpStatus = 502, reason = null, detail = null } = {}) {
    super(message);
    this.name = 'GeminiError';
    this.httpStatus = httpStatus;
    this.reason = reason;
    this.detail = detail;
  }
}

const RETRYABLE = new Set([429, 500, 502, 503, 504]);

export function createGeminiClient(config) {
  const { apiKey, model, baseUrl, timeoutMs } = config.gemini;
  const requests = [];

  async function callOnce(body) {
    const url = `${baseUrl}/models/${model}:generateContent`;
    let response;
    try {
      response = await fetch(url, {
        method: 'POST',
        headers: { 'content-type': 'application/json', 'x-goog-api-key': apiKey },
        body: JSON.stringify(body),
        signal: AbortSignal.timeout(timeoutMs),
      });
    } catch (error) {
      throw new GeminiError(`Could not reach Gemini (${error.name}). Check the network and GEMINI_API_KEY.`, {
        httpStatus: 503,
        detail: error.message,
      });
    }

    const raw = await response.text();
    let json = null;
    try {
      json = JSON.parse(raw);
    } catch {
      throw new GeminiError(`Gemini sent a response that is not JSON (HTTP ${response.status}).`, {
        httpStatus: 502,
        detail: raw.slice(0, 500),
      });
    }

    if (!response.ok) {
      const error = json?.error ?? {};
      throw new GeminiError(error.message || `Gemini refused the request (HTTP ${response.status}).`, {
        httpStatus: RETRYABLE.has(response.status) ? response.status : 502,
        reason: error.status ?? null,
        detail: error.details ?? null,
      });
    }

    return json;
  }

  async function generate(body, log = null) {
    // Snapshot before the caller mutates the conversation further.
    const snapshot = structuredClone(body);
    requests.push(snapshot);
    if (requests.length > 50) requests.shift();
    if (log) log.push(snapshot);

    if (config.dryRun) return dryModelResponse(structuredClone(body), { toolArgs: config.dryRunToolArgs });

    let lastError;
    for (let attempt = 0; attempt < 2; attempt += 1) {
      try {
        return await callOnce(body);
      } catch (error) {
        lastError = error;
        const retryable = error instanceof GeminiError && RETRYABLE.has(error.httpStatus);
        if (!retryable || attempt === 1) break;
        await new Promise((resolve) => setTimeout(resolve, 1500));
      }
    }
    throw lastError;
  }

  return {
    generate,
    requests,
    model,
    dryRun: config.dryRun,
  };
}
