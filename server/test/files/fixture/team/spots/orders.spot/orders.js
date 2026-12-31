const orders = (files) => files.map(({ path, size }) => ({ item: path, title: path, detail: String(size) }))

export default {
  show: async (_, { files }) => orders(await files.receipts.list()),
  attach: async ({ order, receipt }, { files }) => {
    const path = await files.receipts.keep(receipt, `orders/${order}/${receipt.name}`)
    return [{ item: path, title: receipt.name, detail: `${receipt.size} ${receipt.type}`, url: await files.receipts.link(path) }]
  },
  import: async ({ sheets }, { files }) => {
    const rows = await Promise.all(sheets.map(async (sheet) => (await (await files.receipts.read(sheet)).text()).trim().split("\n")))
    return rows.flat().map((row) => ({ item: row, title: row }))
  },
  report: async (_, { files }) => orders((await files.receipts.keep("a,b\n", "reports/today.csv", { type: "text/csv" })) && (await files.receipts.list("reports/"))),
  remove: async ({ path }, { files }) => {
    await files.receipts.delete(path)
  },
}
