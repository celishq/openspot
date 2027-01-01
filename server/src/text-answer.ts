/** An answer of plain text, with the headers `more`. */
export const textAnswer = (body: BodyInit, more?: Record<string, string>) => new Response(body, { headers: { 'content-type': 'text/plain; charset=utf-8', 'x-content-type-options': 'nosniff', ...more } })
