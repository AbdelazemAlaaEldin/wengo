/**
 * Dry mode: a recorded model turn.
 *
 * When there is no GEMINI_API_KEY (or DRY_RUN=1) nothing is sent to Google.
 * Instead the client replays what the model would say for the demo question:
 * first a searchOutings call, then a short answer built from the tool result.
 * The tool, the database, the limit and the chat storage all run for real, so
 * the only thing faked here is the model's wording.
 */

function money(n) {
  return typeof n === 'number' ? `${n} جنيه` : '';
}

function finalTurn(payload) {
  const outings = Array.isArray(payload?.outings) ? payload.outings : [];

  if (payload?.error) {
    return { candidates: [{ content: { role: 'model', parts: [{ text: `مش عارف أكمّل: ${payload.error}` }] }, finishReason: 'STOP' }] };
  }

  if (outings.length === 0) {
    return {
      candidates: [{
        content: {
          role: 'model',
          parts: [{ text: 'مفيش خروجات مطابقة للفلتر ده في الداتا. جرّب تزوّد الميزانية شوية أو تغيّر المدينة.' }],
        },
        finishReason: 'STOP',
      }],
    };
  }

  const lines = outings.slice(0, 3).map((o) => `- ${o.placeName}: ${money(o.costPerPerson)} للفرد (تقييم ${o.visitorsAverageRating}/5)`);
  const text = [
    `لقيت ${outings.length} خروجات مطابقة:`,
    ...lines,
    outings.length > 3 ? 'وفيه غيرهم في الكروت تحت.' : 'الكروت تحت فيها التفاصيل.',
  ].join('\n');

  return { candidates: [{ content: { role: 'model', parts: [{ text }] }, finishReason: 'STOP' }] };
}

export function dryModelResponse(request, { toolArgs } = {}) {
  const contents = request?.contents ?? [];
  const last = contents[contents.length - 1];
  const functionResponse = last?.parts?.find((part) => part.functionResponse)?.functionResponse;

  // The outings found earlier in this reply, so the final wording can quote them.
  const searchResult = [...contents]
    .reverse()
    .flatMap((content) => content?.parts ?? [])
    .find((part) => part.functionResponse?.name === 'searchOutings')?.functionResponse?.response;

  // The search came back: ask for the cards, the way a real model would.
  if (functionResponse?.name === 'searchOutings') {
    const postIds = (functionResponse.response?.outings ?? []).slice(0, 3).map((outing) => outing.postId);
    return {
      dryRun: true,
      candidates: [{
        content: { role: 'model', parts: [{ functionCall: { name: 'showOutingCards', args: { postIds } } }] },
        finishReason: 'STOP',
      }],
    };
  }

  if (functionResponse?.name === 'showOutingCards') {
    return { ...finalTurn(searchResult), dryRun: true };
  }

  if (functionResponse) {
    return { ...finalTurn(functionResponse.response), dryRun: true };
  }

  return {
    dryRun: true,
    candidates: [{
      content: {
        role: 'model',
        parts: [{
          functionCall: {
            name: 'searchOutings',
            args: {
              city: toolArgs?.city ?? 'Alexandria',
              maxCostPerPerson: toolArgs?.maxCostPerPerson ?? 200,
              limit: toolArgs?.limit ?? 5,
            },
          },
        }],
      },
      finishReason: 'STOP',
    }],
  };
}
