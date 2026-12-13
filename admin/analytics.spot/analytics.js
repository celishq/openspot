const SQL = `SELECT blob1 AS event,
  sumIf(_sample_interval, timestamp > NOW() - INTERVAL '1' DAY) AS today,
  SUM(_sample_interval) AS month
FROM openspot_usage
WHERE timestamp > NOW() - INTERVAL '30' DAY
GROUP BY event
ORDER BY event
FORMAT JSON`

export default {
  async show(_, env) {
    const answer = await env.fetch("https://openspot.sh/analytics/sql", { method: "POST", body: SQL })
    if (!answer.ok) throw new Error(`openspot.sh answered ${answer.status}: ${(await answer.text()).split("\n")[0]}`)
    const { data } = await answer.json()
    if (!data.length) return [{ item: "none", title: "No usage yet" }]
    return data.map((row) => ({ item: row.event, title: row.event, detail: `${row.today} today, ${row.month} in 30 days` }))
  },
}
