---
draft: true
---

# Keep files

A spot on a server can keep files, such as receipts and exports, in a bucket of yours. This spot attaches a receipt to an order, and lists
the receipts it has.

`spots/orders.spot/spot.toml`:

```toml
main = "orders.js"
title = "Orders"
icon = "shippingbox"

[bindings]
receipts = { files = "receipts" }

[actions.attach]
title = "Attach a receipt"
icon = "paperclip"
close = false
inputs.order = "text"
inputs.receipt = "file"
```

`spots/orders.spot/orders.js`:

```js norun
const list = async ({ files }) => {
  const kept = await files.receipts.list('orders/')
  return Promise.all(kept.map(async ({ path }) => ({
    item: path, title: path.split('/').pop(), detail: path.split('/')[1], url: await files.receipts.link(path),
  })))
}

export default {
  show: (input, env) => list(env),
  async attach({ order, receipt }, env) {
    if (!order || !receipt) return [
      { form: 'attach', title: 'Attach a receipt' },
      { field: 'order', title: 'Order', required: true },
      { field: 'receipt', title: 'Receipt', type: 'file', required: true },
    ]
    await env.files.receipts.keep(receipt, `orders/${order}/${receipt.name}`)
  },
}
```

`env.files.receipts` is the bucket that the spot binds as `receipts`.

## Name the bucket

In `server.toml`, name the variable that holds it. The address holds the keys of the bucket, so it never goes in the file:

```toml
[roles.support]
members = ["alice"]
can = ["orders"]

[files]
receipts = { env = "RECEIPTS" }
```

The variable is an address with an access key, its secret and the name of the bucket. Any storage that speaks S3 will do:

```text
RECEIPTS=https://<key>:<secret>@<account>.r2.cloudflarestorage.com/receipts
RECEIPTS=https://<key>:<secret>@s3.eu-central-1.amazonaws.com/receipts?region=eu-central-1
RECEIPTS=http://<key>:<secret>@10.0.0.6:9000/receipts
```

- Write a `/` in the secret as `%2F`, and a `+` as `%2B`.
- People's browsers and Macs send files straight to this address, so it must be one that they reach too, and not only your server.
- When people open your server over `https`, the address needs `https` too, since a browser blocks the rest.

**On Cloudflare,** make the bucket with `npx wrangler r2 bucket create receipts` and its keys under R2 › Manage API tokens. Then run
`npx wrangler secret put RECEIPTS`, and put the address in `.dev.vars` for `npx wrangler dev`.

**On your own machine,** put the address in the [environment or `.env`](your-own-machine.md#give-it-your-keys).

## Let browsers send files to it

A browser sends a file to another address only when that address allows it, which is called CORS. To allow it, put the address of the bucket
in `.env` and run this once, wherever your storage is:

```sh norun
npx openspot-server files --from https://spots.example.com
```

- `--from` is the address that people open your server at. Without it, the command takes `url` from `server.toml`. Run it once for each address,
  such as `http://localhost:8787` for tests.
- The command also has the bucket delete what people sent and no spot kept, a day later.
- It changes no other rule of the bucket, and you can run it again.
- It needs keys that can change the rules of the bucket. Your server doesn't, so give it keys that only read and write files.
- The Mac app needs no such rule. It sends a file only to an `https` address, or to `localhost`.

If your storage can't take these rules from a command, add them yourself: `PUT` from the address of your server with the header `content-type`,
and an end after 1 day for each file whose path starts with `~uploads/`.

## Take a file from people

Give the action an input of type `file`, or `[file]` for more than one, and show a field of the same name and type in its form. The browser and
the Mac app then send the file by themselves, and your action gets what came:

| Key    | Is                              |
| ------ | ------------------------------- |
| `name` | Its name, such as `receipt.pdf`. |
| `size` | Its bytes.                      |
| `type` | Its type, such as `application/pdf`, as the sender says it. |

- `keep` it within a day, or it's gone. A job that waits for approval should keep it before it waits.
- A file can hold up to 5 GB. It goes straight to the bucket, not through your server.
- Only a member who can run the action can send a file for it.
- A spot that takes files binds one bucket.

## Work with files

| `env.files.<binding>`             | Does                                                                     |
| --------------------------------- | ------------------------------------------------------------------------ |
| `keep(file, path)`                | Keeps a file that someone sent as `path`, in place of the one that was there, and gives the path. |
| `keep(text, path, { type })`      | Writes a text, such as an export, with a type such as `text/csv`.        |
| `list(folder, { after })`         | Up to 1,000 files whose path starts with `folder`, each with its `path`, `size` and `changed`. `after` is the last path you have. |
| `read(file)`                      | A file by its path, or one that someone sent, as a [`Response`](https://developer.mozilla.org/en-US/docs/Web/API/Response): `await (await files.receipts.read(path)).text()`. |
| `link(path, { name, seconds })`   | A link that downloads it, as `name`, for 5 minutes or for `seconds`.     |
| `delete(path)`                    | Deletes it, if it's there.                                               |

Anyone who has a link can use it until it ends, so make one only for a person who can see the file.

A server can hold only a small file whole. To give people a large one, `link` to it.

## See also

- [Use a database](databases.md) keeps the facts of an order, with the path of its receipt.
- [Know what roles don't cover](people-and-roles.md#know-what-roles-dont-cover) says why a binding doesn't guard a bucket from your other spots.
